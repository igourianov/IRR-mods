<#
.SYNOPSIS
	Copy Lua mods from this workspace into the game's UE4SS Mods folder, and hand pak mods to tools\pak\pak.ps1.

.DESCRIPTION
	A build bumps the patch segment of the mod's version in mod.txt when the mod folder has uncommitted changes.
	A Lua mod gets the shared modules in lib\ copied into its Scripts\lib folder, and a change to lib\ counts as a change to every Lua mod. A pak mod counts only its own folder, since a version stands for a change to the mod's own edits.
	A mod whose mod.txt names a pak is a pak mod. tools\pak\pak.ps1 builds and installs it, after the version bump. A pak mod that registers gameplay tags gets a coop pak too, from the same build. -Coop installs that one instead of the standard pak.
	Packaging and release live in publish.ps1.

.EXAMPLE
	.\tools\build\build.ps1                             # deploy all mods
	.\tools\build\build.ps1 likhos-point-and-shoot      # deploy one mod
	.\tools\build\build.ps1 likhos-rebalance -Coop      # install the coop pak
#>
[CmdletBinding()]
param(
	[Parameter(Position = 0)]
	[string[]] $Mods,
	[switch] $Coop
)

$ErrorActionPreference = 'Stop'
$root = Split-Path (Split-Path $PSScriptRoot)

# ---------------------------------------------------------------- config
$cfgPath = Join-Path $PSScriptRoot 'build.config.json'
if (-not (Test-Path $cfgPath)) {
	Write-Error @"
build.config.json not found.
Copy tools\build\build.config.example.json to tools\build\build.config.json and set your game path.
(It is gitignored - it holds a machine-specific path.)
"@
}
$cfg = Get-Content $cfgPath -Raw | ConvertFrom-Json

$gameDir = $cfg.game.dir
if (-not (Test-Path $gameDir)) { Write-Error "Game dir not found: $gameDir" }

$modsDir = Join-Path $gameDir $cfg.ue4ss.modsDir
if (-not (Test-Path $modsDir)) {
	Write-Error @"
UE4SS Mods folder not found: $modsDir
Install UE4SS first, launch the game once, and confirm UE4SS.log appears.
"@
}

# ---------------------------------------------------------------- discover
function Get-WorkspaceMods {
	Get-ChildItem -Path $root -Directory |
		Where-Object { Test-Path (Join-Path $_.FullName 'mod.txt') } |
		Select-Object -ExpandProperty Name
}

if (-not $Mods -or $Mods.Count -eq 0) { $Mods = Get-WorkspaceMods }
if (-not $Mods) { Write-Error 'No mods found (a mod folder must contain mod.txt).' }

# ---------------------------------------------------------------- validate
# A tab-completed argument like .\likhos-point-and-shoot\ would otherwise leak into deploy paths.
$Mods = $Mods | ForEach-Object { Split-Path $_.TrimEnd('\', '/') -Leaf }
foreach ($m in $Mods) {
	if (-not (Test-Path (Join-Path $root $m))) { Write-Error "No such mod: $m" }
}

# ---------------------------------------------------------------- deploy
# A version is bumped only when its mod folder has uncommitted changes, so rebuilding unchanged code keeps its version.
# The bumped mod.txt keeps the folder dirty, so later builds bump again until it is committed.
$gitAvailable = (Get-Command git -ErrorAction SilentlyContinue) -and (git -C $root rev-parse --is-inside-work-tree 2>$null) -eq 'true'
if (-not $gitAvailable) { Write-Warning 'Git not available. Every build bumps the version.' }
$versionPattern = '(?m)^(\s*version\s*=\s*")(\d+)\.(\d+)\.(\d+)(")'
$libFiles = Get-ChildItem (Join-Path $root 'lib') -Filter *.lua -File

foreach ($m in $Mods) {
	$src    = Join-Path $root $m
	$dest   = Join-Path $modsDir $m
	$modTxt = Join-Path $src 'mod.txt'

	$text = [System.IO.File]::ReadAllText($modTxt)
	$pakMatch = [regex]::Match($text, '(?m)^\s*pak\s*=\s*"([^"]+)"')
	$sources = if ($pakMatch.Success) { @($m) } else { @($m, 'lib') }
	$match = [regex]::Match($text, $versionPattern)
	$version = $null
	if ($match.Success) {
		$g = $match.Groups
		$majorMinor = "$($g[2].Value).$($g[3].Value)"
		$version = "$majorMinor.$($g[4].Value)"
		if (-not $gitAvailable -or (git -C $root status --porcelain -- $sources)) {
			$version = "$majorMinor.$([int]$g[4].Value + 1)"
			$text = $text.Remove($match.Index, $match.Length).Insert($match.Index, "$($g[1].Value)$version$($g[5].Value)")
			[System.IO.File]::WriteAllText($modTxt, $text, [System.Text.UTF8Encoding]::new($false))
		}
	} else {
		Write-Warning "${m}: mod.txt has no version=`"major.minor.patch`" line. Deploying without a version bump."
	}

	$label = if ($version) { "$m v$version" } else { $m }

	if ($pakMatch.Success) {
		$installed = & (Join-Path $root 'tools\pak\pak.ps1') -ModDir $src -PakName $pakMatch.Groups[1].Value -GameDir $gameDir -Module $cfg.game.module -Ue4ssDir (Split-Path $modsDir) -Coop:$Coop
		Write-Host "packed   $label  -> $installed" -ForegroundColor Green
	} else {
		if (Test-Path (Join-Path $src 'Scripts\lib')) { Write-Error "${m}: Scripts has its own lib folder, which the copy from lib would overwrite." }

		if (Test-Path $dest) {
			# A deploy from an older symlink build is removed as a link, so the workspace it points at survives.
			$item = Get-Item $dest -Force
			if ($item.LinkType) { $item.Delete() }
			else { Remove-Item $dest -Recurse -Force }
		}

		Copy-Item $src $dest -Recurse -Force
		$libDest = New-Item -ItemType Directory -Force (Join-Path $dest 'Scripts\lib')
		Copy-Item $libFiles.FullName $libDest -Force
		Write-Host "copied   $label  -> $dest" -ForegroundColor Green
	}
}

Write-Host ''
Write-Host 'Done. Launch the game; the UE4SS console should log the mod loading.'
