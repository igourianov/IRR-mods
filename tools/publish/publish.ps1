<#
.SYNOPSIS
	Package a mod as dist\<mod>.zip and upload it to Nexus Mods as a new version of an existing mod file.

.DESCRIPTION
	Zips the mod folder from this workspace, then publishes it through the Nexus v3 upload
	API under the version in its mod.txt. The zip holds the bare mod folder, so extracting
	it into ue4ss\Mods installs the mod. A Lua mod's zip also holds the shared modules from
	lib\ in its Scripts\lib folder, as build.ps1 deploys it. A pak mod's zip holds ~mods\<pak> from the last
	build.ps1 run instead, so extracting it into Content\Paks installs the mod.

	A pak mod whose config entry has coop_file_id also publishes its coop pak from dist\coop,
	as dist\<mod>-coop.zip, to that file on the same mod page under the same version. A file
	already live at that version is skipped, so a rerun after a failed upload publishes only
	the file still behind.

	The line items of every CHANGELOG.md section newer than the version live on Nexus, up to
	the version being published, are posted as that version's changelog as plain text lines.

	Needs publish.config.json (mod_id and file_id per mod) and a personal API key in
	nexus-api.key. The mod file must already exist on Nexus: upload the first file by
	hand, then take its file_id from the Files tab URL.

.EXAMPLE
	.\tools\publish\publish.ps1                                   # publish the only configured mod
	.\tools\publish\publish.ps1 likhos-point-and-shoot            # publish one mod
	.\tools\publish\publish.ps1 likhos-point-and-shoot -DryRun    # pack the zip, show the request, upload nothing
#>
[CmdletBinding()]
param(
	[Parameter(Position = 0)]
	[string] $Mod,
	[string] $ApiKey,
	[ValidateSet('main', 'optional', 'miscellaneous')]
	[string] $Category,
	[switch] $NoArchive,
	[switch] $NoBumpModVersion,
	[switch] $Force,
	[switch] $DryRun
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$root = Split-Path (Split-Path $PSScriptRoot)

$apiRoot = 'https://api.nexusmods.com/v3'
# Anything larger needs a multipart upload, which this script does not implement.
$maxSizeBytes = 100MB

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

# ---------------------------------------------------------------- helpers
function Get-ApiKey {
	if ($ApiKey) { return $ApiKey }

	$keyPath = Join-Path $PSScriptRoot 'nexus-api.key'
	if (-not (Test-Path $keyPath -PathType Leaf)) {
		Write-Error @"
nexus-api.key not found.
Create it in tools\publish\ holding your personal key from https://www.nexusmods.com/settings/api-keys, or pass -ApiKey.
(It is gitignored - it is a credential.)
"@
	}

	$key = [System.IO.File]::ReadAllText($keyPath).Trim()
	if (-not $key) { Write-Error 'nexus-api.key is empty.' }
	return $key
}

function New-ModArchive {
	param([string] $Source, [string] $Path, [string] $Folder = (Split-Path $Source -Leaf), [System.IO.FileInfo[]] $Lib = @())

	if (Test-Path $Path) { Remove-Item $Path -Force }
	# A file is taken alone: -Recurse on a file path also matches its name in subfolders, e.g. dist\coop\<pak> beside dist\<pak>.
	$isFile = Test-Path $Source -PathType Leaf
	$base = if ($isFile) { Split-Path $Source } else { $Source }
	$sources = if ($isFile) { Get-Item $Source } else { Get-ChildItem $Source -Recurse -File }

	# Entries are written one by one so their names use '/'. Backslash names extract as flat files outside Windows Explorer.
	$zip = [System.IO.Compression.ZipFile]::Open($Path, 'Create')
	try {
		foreach ($file in $sources) {
			# Personal overrides of the shipped config.lua, gitignored.
			if ($file.Name -eq 'config_local.lua') { continue }
			$entry = "$Folder/" + ($file.FullName.Substring($base.Length + 1) -replace '\\', '/')
			[System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $file.FullName, $entry) | Out-Null
		}
		foreach ($file in $Lib) {
			[System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $file.FullName, "$Folder/Scripts/lib/$($file.Name)") | Out-Null
		}
	} finally {
		$zip.Dispose()
	}
}

function Get-ProblemDetail {
	param($ErrorRecord)

	# PowerShell 7 has already read the response body into ErrorDetails. Its HttpResponseMessage has no GetResponseStream.
	$response = $ErrorRecord.Exception.Response
	$body = $ErrorRecord.ErrorDetails.Message
	if (-not $response -or -not $body) { return $ErrorRecord.Exception.Message }
	return "$([int]$response.StatusCode) $body"
}

function Invoke-NexusApi {
	param([string] $Method, [string] $Path, $Body)

	$request = @{
		Method  = $Method
		Uri     = "$apiRoot$Path"
		Headers = @{ apikey = $script:apiKey }
	}
	if ($Body) {
		$request.Body = ($Body | ConvertTo-Json -Depth 4 -Compress)
		$request.ContentType = 'application/json'
	}

	try { $response = Invoke-RestMethod @request }
	catch { Write-Error "$Method $Path failed: $(Get-ProblemDetail $_)" }
	return $response.data
}

function Get-LiveVersion {
	param([string] $FileId)

	$live = (Invoke-NexusApi -Method Get -Path "/mod-files/$FileId/versions").versions |
		Where-Object { $_.category -notin @('archived', 'old_version', 'removed') } |
		Select-Object -First 1
	return $live
}

# False when the file already has the version.
function Test-NewerVersion {
	param([string] $FileId, [string] $Live, [string] $Version)

	if (-not $Live) { return $true }

	if ($Live -eq $Version) {
		Write-Host "skipping mod file $FileId, already at $Version" -ForegroundColor Yellow
		return $false
	}

	$published = New-Object Version
	$staged = New-Object Version
	if ([Version]::TryParse($Live, [ref]$published) -and [Version]::TryParse($Version, [ref]$staged) -and $staged -lt $published) {
		Write-Error "$Version is older than the published $Live on mod file $FileId. Pass -Force to publish it anyway."
	}

	Write-Host "replacing $Live -> $Version on mod file $FileId" -ForegroundColor Yellow
	return $true
}

function Get-Changelog {
	param([string] $Path, [string] $Live, [string] $Version)

	$since = New-Object Version
	$until = New-Object Version
	# A placeholder first upload (e.g. '1') is not a version, so every changelog section counts as new.
	if ($Live -and -not [Version]::TryParse($Live, [ref]$since)) { $Live = '' }
	if (-not [Version]::TryParse($Version, [ref]$until)) { Write-Error "Version '$Version' is not a version. Cannot select changelog sections." }

	if (-not (Test-Path $Path -PathType Leaf)) {
		Write-Warning "$Path not found. Publishing without a changelog."
		return ''
	}

	$lines = New-Object System.Collections.Generic.List[string]
	$include = $false
	foreach ($line in [System.IO.File]::ReadAllLines($Path)) {
		$heading = [regex]::Match($line, '^\s*#+\s*(.*?)\s*$')
		if ($heading.Success) {
			$section = New-Object Version
			if (-not [Version]::TryParse($heading.Groups[1].Value, [ref]$section)) { Write-Error "$Path heading '$line' is not a version." }
			$include = (-not $Live -or $section -gt $since) -and $section -le $until
			continue
		}
		if (-not $include) { continue }

		$text = ($line -replace '^\s*[-*+]\s+', '').Trim()
		if ($text) { $lines.Add($text) }
	}

	if ($lines.Count -eq 0) { Write-Warning "$Path has no changes between the published '$Live' and $Version. Publishing without a changelog." }
	return $lines -join "`n"
}

# ---------------------------------------------------------------- config
$cfgPath = Join-Path $PSScriptRoot 'publish.config.json'
if (-not (Test-Path $cfgPath)) { Write-Error 'publish.config.json not found.' }
$cfg = Get-Content $cfgPath -Raw | ConvertFrom-Json

$entries = $cfg.mods.PSObject.Properties
if (-not $Mod) {
	if (@($entries).Count -ne 1) { Write-Error "Specify a mod. publish.config.json lists: $(($entries | ForEach-Object Name) -join ', ')" }
	$Mod = @($entries)[0].Name
}
# A tab-completed argument like .\likhos-point-and-shoot\ would otherwise miss its config entry.
$Mod = Split-Path $Mod.TrimEnd('\', '/') -Leaf

$entry = $entries[$Mod]
if (-not $entry) { Write-Error "No entry for $Mod in publish.config.json." }
$settings = $entry.Value

$fileId = $settings.file_id
if (-not $fileId) {
	Write-Error @"
No file_id for $Mod in publish.config.json.
Upload the mod's first file on Nexus by hand, then copy file_id out of the Files tab URL:
https://www.nexusmods.com/$($cfg.nexus.game)/mods/$($settings.mod_id)?tab=files
"@
}

# ---------------------------------------------------------------- package
$src = Join-Path $root $Mod
$modTxt = Join-Path $src 'mod.txt'
if (-not (Test-Path $modTxt)) { Write-Error "No such mod: $src (a mod folder must contain mod.txt)." }

$modText = [System.IO.File]::ReadAllText($modTxt)
$versionMatch = [regex]::Match($modText, '(?m)^\s*version\s*=\s*"([^"]+)"')
if (-not $versionMatch.Success) { Write-Error "$modTxt has no version entry." }
$version = $versionMatch.Groups[1].Value

if ($version -notmatch '^[a-zA-Z0-9.-]+$' -or $version.Length -gt 50) {
	Write-Error "Version '$version' is rejected by Nexus. Allowed: letters, digits and .- up to 50 chars."
}

$distDir = Join-Path $root 'dist'
New-Item -ItemType Directory -Force $distDir | Out-Null
$pakMatch = [regex]::Match($modText,'(?m)^\s*pak\s*=\s*"([^"]+)"')

# The standard file comes first: it carries the changelog and is the primary mod manager download.
$files = @(@{ Id = $fileId; Name = "$Mod.zip"; PakDir = $distDir; Standard = $true; Description = $settings.description })
if ($settings.coop_file_id) {
	if (-not $pakMatch.Success) { Write-Error "$Mod has coop_file_id in publish.config.json but is not a pak mod." }
	$files += @{ Id = $settings.coop_file_id; Name = "$Mod-coop.zip"; PakDir = Join-Path $distDir 'coop'; Standard = $false; Description = $settings.coop_description }
}

if ($pakMatch.Success) {
	# build.ps1 bumps mod.txt before it packs, so a pak older than any mod file or pak.ps1 predates the last change.
	$newest = Get-ChildItem $src, (Join-Path $root 'tools\pak') -Recurse -File | Sort-Object LastWriteTime | Select-Object -Last 1
	foreach ($file in $files) {
		$file.Pak = Join-Path $file.PakDir $pakMatch.Groups[1].Value
		if (-not (Test-Path $file.Pak) -or (Get-Item $file.Pak).LastWriteTime -lt $newest.LastWriteTime) {
			Write-Error "$($file.Pak) is missing or older than $($newest.Name). Run .\tools\build\build.ps1 $Mod first."
		}
	}
}

foreach ($file in $files) {
	$file.Archive = Join-Path $distDir $file.Name
	if ($pakMatch.Success) {
		New-ModArchive -Source $file.Pak -Path $file.Archive -Folder '~mods'
	} else {
		New-ModArchive -Source $src -Path $file.Archive -Lib (Get-ChildItem (Join-Path $root 'lib') -Filter *.lua -File)
	}
	Write-Host "packed $Mod v$version -> $($file.Archive)" -ForegroundColor Green

	$file.Size = (Get-Item $file.Archive).Length
	if ($file.Size -gt $maxSizeBytes) {
		Write-Error "$($file.Name) is $([math]::Round($file.Size / 1MB, 1)) MiB. Files over 100 MiB need a multipart upload, which this script does not implement."
	}
}

# ---------------------------------------------------------------- publish
$fileCategory = if ($Category) { $Category } elseif ($settings.category) { $settings.category } else { 'main' }
$bumpModVersion = if ($NoBumpModVersion) { $false } elseif ($null -ne $settings.update_mod_version) { [bool]$settings.update_mod_version } else { $true }

$script:apiKey = Get-ApiKey
foreach ($file in $files) {
	$live = Get-LiveVersion -FileId $file.Id
	$file.Live = $live.version
	# A description belongs to one version and no endpoint edits it afterwards, so each new version is sent one: the configured text, else the live version's.
	if (-not $file.Description) { $file.Description = $live.description }
	$file.Publish = $Force -or (Test-NewerVersion -FileId $file.Id -Live $file.Live -Version $version)
}
if (-not @($files | Where-Object { $_.Publish }).Count) { Write-Error "$version is already published on every mod file of $Mod. Build a new version or pass -Force." }

# The changelog is one per mod page version, so it goes with the standard file only.
$standard = $files[0]
$changelogRequest = @{ version = $version }
if ($standard.Publish) { $changelogRequest.changelog = Get-Changelog -Path (Join-Path $src 'CHANGELOG.md') -Live $standard.Live -Version $version }
if ($changelogRequest.changelog) {
	# The changelogs endpoint takes the v3 mod id, not the game-scoped id from the mod page URL.
	$changelogPath = "/mods/$((Invoke-NexusApi -Method Get -Path "/games/$($cfg.nexus.game)/mods/$($settings.mod_id)").id)/changelogs"
}

foreach ($file in $files) {
	if (-not $file.Publish) { continue }

	$versionRequest = @{
		upload_id                    = $null
		name                         = $file.Name
		description                  = $file.Description
		version                      = $version
		file_category                = $fileCategory
		archive_existing_file        = (-not $NoArchive)
		update_mod_version           = $bumpModVersion
		primary_mod_manager_download = ($file.Standard -and $fileCategory -eq 'main')
	}

	Write-Host "publishing $($file.Name) v$version -> mod file $($file.Id) ($fileCategory, $([math]::Round($file.Size / 1MB, 2)) MiB)"

	if ($DryRun) {
		Write-Host "dry run. POST /mod-files/$($file.Id)/versions would send:" -ForegroundColor Yellow
		Write-Host ($versionRequest | ConvertTo-Json -Depth 4)
	} else {
		$upload = Invoke-NexusApi -Method Post -Path '/uploads' -Body @{ size_bytes = $file.Size; filename = $file.Name }

		# Both headers are part of the presigned signature and must match exactly.
		try {
			Invoke-WebRequest -Method Put -Uri $upload.presigned_url -InFile $file.Archive -ContentType 'application/octet-stream' -Headers @{ 'Content-Disposition' = "attachment; filename=`"$($file.Name)`"" } -UseBasicParsing | Out-Null
		} catch {
			Write-Error "Upload of $($file.Archive) failed: $(Get-ProblemDetail $_)"
		}

		$state = (Invoke-NexusApi -Method Post -Path "/uploads/$($upload.id)/finalise").state
		$attempts = 0
		while ($state -ne 'available') {
			if ($attempts -ge 60) { Write-Error "Upload $($upload.id) is still '$state' after 2 minutes." }
			Start-Sleep -Seconds 2
			$attempts++
			$state = (Invoke-NexusApi -Method Get -Path "/uploads/$($upload.id)").state
		}

		$versionRequest.upload_id = $upload.id
		$created = Invoke-NexusApi -Method Post -Path "/mod-files/$($file.Id)/versions" -Body $versionRequest
		Write-Host "published version $($created.version.id)" -ForegroundColor Green
	}

	if ($file.Standard -and $changelogRequest.changelog) {
		if ($DryRun) {
			Write-Host "POST $changelogPath would send:" -ForegroundColor Yellow
			Write-Host ($changelogRequest | ConvertTo-Json -Depth 4)
		} else {
			Invoke-NexusApi -Method Post -Path $changelogPath -Body $changelogRequest | Out-Null
			Write-Host "added changelog for $version" -ForegroundColor Green
		}
	}
}

if (-not $DryRun) { Write-Host "https://www.nexusmods.com/$($cfg.nexus.game)/mods/$($settings.mod_id)" }
