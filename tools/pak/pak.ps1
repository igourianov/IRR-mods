<#
.SYNOPSIS
	Build one pak mod from the edit lists in its folder and install it.

.DESCRIPTION
	Called by build.ps1 after it bumps the mod's version, so the pak is always newer than the mod.txt publish.ps1 compares it with. Not meant to be run on its own.
	The pinned tools a pak build needs, repak and UAssetGUI, are downloaded into tools\<name> on first use.
	A pak build also needs the game's usmap, which UE4SS generates in game into its own folder.
	The game data the build reads is cached in cache\, stamped with the game's Steam build ID and the usmap and UAssetGUI it was made with. A different stamp empties the cache. A new build ID first needs a usmap generated after the update, or the build stops.
	The mod's files are staged into stage\<mod>, which stays until that mod's next build, packed by repak into dist\<pak> and copied into Content\Paks\~mods. Returns the installed pak's path.
	A mod whose build stages a tag file or container items also gets a coop pak in dist\coop\<pak>, packed from the same stage without them. The game matches players in public co-op by a hash of the tag list, so only a pak that registers no tags can play there with players who don't run the mod. A mod with container items registers a marker tag, Mod.<mod folder>, so the game refuses players who don't have them. -Coop installs the coop pak instead of the standard one.
	Each stage below runs only when the mod folder has its edit list, so a mod stages only the edits it lists.
	Moves every weapon listed in reclass.json to its new class, checked against the game's own DefaultGameplayTags.ini.
	A weapon's class is the parent of its item tag (Inventory.Items.Weapons.<Class>.<Name>), so a move renames the tag.
	The new tag and a redirect from the old one go into the mod's own tag file, Config/Tags/<mod folder>.ini, which the engine loads beside every other tag file. The engine applies redirects when it loads cooked assets and saves, so every item definition, loadout and preset that names the old tag follows. The old tag stays registered, since a tag file can't remove one.
	Then stages a renamed copy of every cooked asset listed in clone.json, e.g. a slot class with one of its tags renamed.
	Then it extracts every cooked asset listed in retarget.json and points its references to one asset at another, e.g. a weapon preset's mag from the 5.56 mag preset to the 300 BLK one.
	Then it extracts every item definition listed in stats.json and sets its stat values, e.g. the 7.62x39 HP round's damage or the adrenaline injector's stamina recovery, and which stamina a StaminaBoost effect influences and for how long (StaminaDuration), e.g. a food item's arm stamina instead of body stamina, and a HealOverTime effect's total heal and duration, e.g. a food item's. An Ergonomics stat the definition doesn't carry yet is added, e.g. a red dot's. A stat value set to 0 has its entry removed instead, so the game shows no stat rather than 0 or -0. <Stat>From copies a stat with its effect from another item definition, e.g. a StaminaBoost onto pork pâté from canned corn. A definition also listed in retarget.json gets its retarget here, since both stages write the same file.
	Then it extracts every asset listed in supported.json and sets the tags a slot or supported-items list accepts, e.g. which muzzle devices a 5.56 barrel takes or which rounds a weapon's chamber and mag well take. An asset also listed in stats.json gets them in the stats stage.
	Then it turns every item definition listed in containers.json into a container item, built from a container item definition used as template, e.g. the IFAK into a medical pouch with a 2 x 4 grid. The item keeps its tag, item class, appearance, footprint, loot chances and weight, and loses everything else, e.g. its use context and its uses stat.
	Then it extracts every NPC loadout preset listed in loadouts.json and sets the weapons it picks from, each with its weight.
	Then it extracts every loot container preset listed in loot.json and sets its loot generation settings, e.g. how many ammo stacks an ammo box holds.
	Then it extracts every material instance listed in materials.json and sets scalar parameters it overrides, e.g. a scope's chromatic aberration amount.
	Then it gives every flashlight and IR illuminator Blueprint listed in lights.json its own beam: a light profile with a flood and, when listed, a hot spot, made from the game's LEDBeam1, and the cone, range and intensity that go with it.
	Last, it extracts every Blueprint listed in defaults.json and sets values on its class default object, e.g. a grenade's damage, or on one of its default subobjects, e.g. a grenade's ProjectileMovement. A key is a dotted path that can reach into structs and arrays, e.g. a curve key's time. A float property only native code sets is created, vouched for by the usmap alone.
	Every read of game data goes through the cache: the tag ini as extracted and each asset as UAssetGUI's JSON, stored only once its unedited round trip reproduces the game's bytes. A cached read runs neither repak nor UAssetGUI. Each edited asset UAssetGUI writes is kept there too, by the hash of its JSON, so an edit that gives the same JSON as before is copied into the staged tree instead of rebuilt.
#>
[CmdletBinding()]
param(
	# The pak mod's folder, holding any of reclass.json, clone.json, retarget.json, stats.json, supported.json, containers.json, loadouts.json, loot.json, materials.json, lights.json and defaults.json.
	[Parameter(Mandatory)] [string] $ModDir,
	# The pak's file name, from pak= in mod.txt.
	[Parameter(Mandatory)] [string] $PakName,
	[Parameter(Mandatory)] [string] $GameDir,
	# The game's module folder under GameDir, e.g. Test_C.
	[Parameter(Mandatory)] [string] $Module,
	# The UE4SS folder, where UE4SS writes the usmap.
	[Parameter(Mandatory)] [string] $Ue4ssDir,
	# Install the coop pak, when the mod has one.
	[switch] $Coop
)

$ErrorActionPreference = 'Stop'
$root = Split-Path (Split-Path $PSScriptRoot)
$PaksDir = Join-Path $GameDir "$Module\Content\Paks"
$steamAppId = 2116120

# ---------------------------------------------------------------- tools
# Pinned so a pak build is reproducible. $pakVersion must match the game's own paks (repak info on a game pak).
$tools = @{
	repak     = @{ Url = 'https://github.com/trumank/repak/releases/download/v0.2.3/repak_cli-x86_64-pc-windows-msvc.zip'; Sha256 = '6720d602144d75df477a99d5bedb6ea780997546afc335901d4937cafeaa73fa'; Exe = 'repak.exe' }
	UAssetGUI = @{ Url = 'https://github.com/atenfyr/UAssetGUI/releases/download/v1.1.0/UAssetGUI.exe'; Sha256 = 'b7d75c0893f1a60e565853ae638bc21f2416cd12c2d9d854e297abb87ceb3263'; Exe = 'UAssetGUI.exe' }
}
$pakVersion = 'V11'

function Get-Tool {
	param([string] $Name)
	$tool = $tools[$Name]
	$dir = Join-Path $root "tools\$Name"
	$exe = Join-Path $dir $tool.Exe
	if (Test-Path $exe) { return $exe }

	$download = Join-Path $root "tmp.$([System.IO.Path]::GetRandomFileName().Split('.')[0])$([System.IO.Path]::GetExtension($tool.Url))"
	$ProgressPreference = 'SilentlyContinue'
	Invoke-WebRequest $tool.Url -OutFile $download
	$hash = (Get-FileHash $download -Algorithm SHA256).Hash
	if ($hash -ne $tool.Sha256) { Write-Error "$($tool.Url) has SHA256 $hash, expected $($tool.Sha256). Left at $download." }
	New-Item -ItemType Directory -Force $dir | Out-Null
	if ($download.EndsWith('.zip')) {
		Expand-Archive $download $dir -Force
		Remove-Item $download
	} else {
		Move-Item $download $exe
	}
	Write-Host "fetched  $Name -> $dir"
	return $exe
}

$Repak = Get-Tool repak
$UAssetGUI = Get-Tool UAssetGUI

# ---------------------------------------------------------------- usmap
# UAssetGUI reads a usmap only from its own mappings folder, by name. UE4SS names its usmap after a hash, so the newest one is the current game build's.
$usmap = Get-ChildItem $Ue4ssDir -Filter *.usmap -File | Sort-Object LastWriteTime | Select-Object -Last 1
if (-not $usmap) { Write-Error "No usmap in $Ue4ssDir. Generate one in game with UE4SS's mappings dump key after every game patch." }
# UAssetGUI runs in parallel, and parallel instances sharing one usmap file often skip it silently, so each one gets its own copy. Still so in v1.1.1, by name or by full path.
$mappingsDir = Join-Path $env:LOCALAPPDATA 'UAssetGUI\Mappings'
New-Item -ItemType Directory -Force $mappingsDir | Out-Null
$Mappings = @(foreach ($i in 1..[Environment]::ProcessorCount) {
	$name = "$Module-$i"
	$copy = Join-Path $mappingsDir "$name.usmap"
	# Copy-Item keeps the modified time, so a copy with the usmap's size and time is already current.
	$existing = Get-Item $copy -ErrorAction SilentlyContinue
	if (-not $existing -or $existing.Length -ne $usmap.Length -or $existing.LastWriteTimeUtc -ne $usmap.LastWriteTimeUtc) { Copy-Item $usmap.FullName $copy -Force }
	$name
})

# ---------------------------------------------------------------- cache
# The cache holds what UAssetGUI made of the game's assets, so it is valid for one game build, usmap and UAssetGUI only.
# The game's Steam manifest sits in the library's steamapps folder, two levels above the game dir.
$manifest = Join-Path (Split-Path (Split-Path $GameDir)) "appmanifest_$steamAppId.acf"
if (-not (Test-Path $manifest)) { Write-Error "No Steam manifest at $manifest. The pak cache needs the game's build ID." }
$manifestText = [System.IO.File]::ReadAllText($manifest)
$buildId = [regex]::Match($manifestText, '"buildid"\s+"(\d+)"').Groups[1].Value
$updated = [regex]::Match($manifestText, '"LastUpdated"\s+"(\d+)"').Groups[1].Value
if (-not $buildId -or -not $updated) { Write-Error "$manifest has no buildid or LastUpdated." }

$CacheDir = Join-Path $root 'cache'
$stampPath = Join-Path $CacheDir 'stamp.txt'
$stamp = "$buildId`n$((Get-FileHash $usmap.FullName).Hash)`n$((Get-FileHash $UAssetGUI).Hash)"
$oldStamp = if (Test-Path $stampPath) { [System.IO.File]::ReadAllText($stampPath) }
if ($stamp -ne $oldStamp) {
	# UE4SS doesn't rename the usmap for a new game build, so only its time tells whether it was regenerated after the update. The cache is kept until it is, so a stopped build loses nothing.
	$updatedAt = [DateTimeOffset]::FromUnixTimeSeconds([long] $updated).LocalDateTime
	if (($oldStamp -split "`n")[0] -ne $buildId -and $usmap.LastWriteTime -le $updatedAt) { Write-Error "The game updated to build $buildId at $($updatedAt.ToString('yyyy-MM-dd HH:mm')), after $($usmap.Name) was generated. Regenerate the usmap in game with UE4SS's mappings dump key." }
	if (Test-Path $CacheDir) { Remove-Item $CacheDir -Recurse -Force }
	New-Item -ItemType Directory $CacheDir | Out-Null
	[System.IO.File]::WriteAllText($stampPath, $stamp)
}

# ---------------------------------------------------------------- stage
# Kept after the build so the staged files can be inspected. Wiped here because only what the edit lists name is staged, and a leftover file would be packed.
$StageDir = Join-Path $root "stage\$(Split-Path $ModDir -Leaf)"
if (Test-Path $StageDir) { Remove-Item $StageDir -Recurse -Force }
New-Item -ItemType Directory $StageDir | Out-Null

$contentDir = 'Test_C/Content'
$iniPath = 'Test_C/Config/DefaultGameplayTags.ini'
$weaponsTag = 'Inventory.Items.Weapons'
$engineVersion = 'VER_UE5_6'

# ---------------------------------------------------------------- game paks
# Only the game's own paks are searched. A deployed copy of this mod in ~mods holds already edited files.
$paks = @{}
foreach ($pak in Get-ChildItem $PaksDir -Filter *.pak -File) {
	$paks[$pak.FullName] = [System.Collections.Generic.HashSet[string]]@(& $Repak list $pak.FullName)
}

function Find-GamePak {
	param([string] $Path)
	$found = @($paks.Keys | Where-Object { $paks[$_].Contains($Path) })
	if ($found.Count -ne 1) { Write-Error "Expected one game pak holding $Path, found $($found.Count): $(($found | Split-Path -Leaf) -join ', ')" }
	$found[0]
}

function Expand-GameFiles {
	param([string[]] $Paths, [string] $To = $StageDir)
	# Without an include, repak extracts everything.
	if (-not $Paths) { return }
	$Paths = @($Paths | Select-Object -Unique)
	# Batched by pak and count: one call with every path overruns the Windows command line limit, which PowerShell reports as a StandardOutputEncoding error.
	foreach ($group in $Paths | Group-Object { Find-GamePak $_ }) {
		$list = @($group.Group)
		for ($i = 0; $i -lt $list.Count; $i += 100) {
			$batch = $list[$i..([math]::Min($i + 99, $list.Count - 1))]
			& $Repak unpack -q -f @($batch | ForEach-Object { '-i'; $_ }) -o $To $group.Name
			if ($LASTEXITCODE) { Write-Error "repak failed to extract $($batch -join ', ') from $(Split-Path $group.Name -Leaf)." }
		}
	}
}

function Get-AssetPath {
	param([string] $Package)
	if (-not $Package.StartsWith('/Game/')) { Write-Error "$Package is not a /Game/ package." }
	"$contentDir/$($Package.Substring(6))"
}

# A missing edit list reads as an empty one, so its stage edits nothing.
function Read-EditList {
	param([string] $Name)
	$path = Join-Path $ModDir "$Name.json"
	if (Test-Path $path) { Get-Content $path -Raw | ConvertFrom-Json } else { [pscustomobject]@{} }
}

# Inside the cache, on its drive, so a filled asset enters the cache by a rename instead of a copy. Kept after a failed build for inspection and wiped by the mod's next one.
$work = Join-Path $CacheDir "work\$(Split-Path $ModDir -Leaf)"
if (Test-Path $work) { Remove-Item $work -Recurse -Force }
New-Item -ItemType Directory $work | Out-Null

# ---------------------------------------------------------------- reclass
# The loadouts stage reads the tag list too, so the ini is read even without reclass.json.
$cachedIni = Join-Path $CacheDir $iniPath
if (-not (Test-Path $cachedIni)) { Expand-GameFiles $iniPath $CacheDir }
$text = [System.IO.File]::ReadAllText($cachedIni)
$eol = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
$lines = [System.Collections.Generic.List[string]]($text -split $eol)

function Find-Lines {
	param([string] $Pattern)
	@(for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match $Pattern) { $i } })
}

function Find-Tag {
	param([string] $Tag)
	Find-Lines "^\+GameplayTagList=\(Tag=`"$([regex]::Escape($Tag))`","
}

# A value of <Class> keeps the weapon's name, <Class>.<Name> renames it. A new name is needed when the game already redirects the kept one elsewhere, as it does Dmr.SVDS.
$reclass = Read-EditList 'reclass'
$tagList = [System.Collections.Generic.List[string]]::new()
$tagRedirects = [System.Collections.Generic.List[string]]::new()
foreach ($entry in $reclass.PSObject.Properties) {
	$name = ($entry.Name -split '\.', 2)[1]
	$class, $newName = $entry.Value -split '\.', 2
	if (-not $newName) { $newName = $name }
	$old = "$weaponsTag.$($entry.Name)"
	$new = "$weaponsTag.$class.$newName"

	if (-not $name) { Write-Error "reclass.json key '$($entry.Name)' is not <Class>.<Name>." }
	if ((Find-Tag "$weaponsTag.$class").Count -ne 1) { Write-Error "Unknown weapon class '$class' for $old." }
	if ((Find-Tag $old).Count -ne 1) { Write-Error "$old is not in the game's tag list." }
	if ((Find-Tag $new).Count) { Write-Error "$new already exists." }
	# A redirect wins over the tag it leaves from, so a new tag the game redirects elsewhere would resolve to that.
	if ((Find-Lines "^\+GameplayTagRedirects=\(OldTagName=`"$([regex]::Escape($new))`"").Count) { Write-Error "The game redirects $new elsewhere. Give the weapon a new name in reclass.json: <Class>.<Name>." }

	# The loadouts stage checks its tags against this list.
	$lines.Add("+GameplayTagList=(Tag=`"$new`",DevComment=`"`")")
	# A tag file is read as a standalone config file, which takes no +/- prefixes. A repeated key adds an entry.
	$tagList.Add("GameplayTagList=(Tag=`"$new`",DevComment=`"`")")
	$tagRedirects.Add("GameplayTagRedirects=(OldTagName=`"$old`",NewTagName=`"$new`")")

	Write-Host "  $($entry.Name) -> $class.$newName"
}

$modName = Split-Path $ModDir -Leaf
# A container item breaks in co-op with a player who doesn't have it, but alone it leaves the tag list as it was, so the game would let them join. No asset uses this tag.
$containers = Read-EditList 'containers'
if (@($containers.PSObject.Properties).Count) { $tagList.Add("GameplayTagList=(Tag=`"Mod.$modName`",DevComment=`"`")") }

# Staged files the coop pak leaves out.
$standardOnly = [System.Collections.Generic.List[string]]::new()
$tagFile = Join-Path $StageDir "Test_C/Config/Tags/$modName.ini"
if ($tagList.Count) {
	$standardOnly.Add($tagFile)
	New-Item -ItemType Directory -Force (Split-Path $tagFile) | Out-Null
	[System.IO.File]::WriteAllText($tagFile, ((@('[/Script/GameplayTags.GameplayTagsList]') + $tagList + $tagRedirects) -join $eol) + $eol, [System.Text.UTF8Encoding]::new($false))
}

# ---------------------------------------------------------------- assets
# Cooked assets are edited as UAssetGUI JSON. Without a usmap their exports stay raw bytes, so only the name map and the import and export tables are touched.
# With -Parse the usmap turns exports into properties, whose names are no longer name map indexes, so renaming a name map entry would leave them behind. Only the clone and retarget stages don't parse. Retarget only adds names, so the stats stage can also retarget its parsed copy.

function Invoke-UAssetGUI {
	param([hashtable[]] $Calls)
	# Every launch starts .NET and loads the usmap, so the calls run in parallel, one per usmap copy.
	# Parallel instances reading one usmap file often skip it silently and leave exports unparsed.
	# Call i reuses the copy of call i - N, so it waits for that one first.
	$processes = [System.Collections.Generic.List[System.Diagnostics.Process]]::new()
	for ($i = 0; $i -lt $Calls.Count; $i++) {
		if ($i -ge $Mappings.Count) { $processes[$i - $Mappings.Count].WaitForExit() }
		$arguments = $Calls[$i].Arguments + @(if ($Calls[$i].Parse) { $Mappings[$i % $Mappings.Count] })
		# A GUI executable: the call operator wouldn't wait for it.
		$process = Start-Process $UAssetGUI -ArgumentList ($arguments | ForEach-Object { "`"$_`"" }) -NoNewWindow -PassThru
		# Without a handle taken while it runs, ExitCode reads null after exit.
		$null = $process.Handle
		$processes.Add($process)
	}
	foreach ($process in $processes) { $process.WaitForExit() }
	for ($i = 0; $i -lt $Calls.Count; $i++) {
		if ($processes[$i].ExitCode) { Write-Error "UAssetGUI $($Calls[$i].Arguments[0..1] -join ' ') failed with exit code $($processes[$i].ExitCode)." }
	}
}

# UAssetGUI writes are queued and run together by Save-QueuedAssets.
$writes = [System.Collections.Generic.List[hashtable]]::new()

function Save-Asset {
	param($Data, [string] $Path, [switch] $Parse, [hashtable] $Read)
	$text = $Data | ConvertTo-Json -Depth 100
	$uexp = $Path -replace '\.uasset$', '.uexp'
	Remove-Item $Path, $uexp -ErrorAction SilentlyContinue
	New-Item -ItemType Directory -Force (Split-Path $Path) | Out-Null

	# An edited asset is kept by the hash of its JSON, so an edit that gives the same JSON as a previous build is copied instead of rebuilt by UAssetGUI.
	# The parse flag is part of the key, since it decides whether UAssetGUI writes with the usmap.
	$built = $null
	if (-not $Read) {
		$built = Join-Path $CacheDir "built\$([Convert]::ToHexString([System.Security.Cryptography.SHA256]::HashData([System.Text.Encoding]::UTF8.GetBytes("$([bool] $Parse)`n$text"))))"
		# The uexp enters the cache last, so an entry with its uexp is whole.
		if (Test-Path "$built.uexp") {
			Copy-Item "$built.uasset" $Path
			Copy-Item "$built.uexp" $uexp
			return
		}
	}

	$json = Join-Path $work "$([System.IO.Path]::GetRandomFileName()).json"
	[System.IO.File]::WriteAllText($json, $text, [System.Text.UTF8Encoding]::new($false))
	$writes.Add(@{ Arguments = @('fromjson', $json, $Path); Parse = [bool] $Parse; Path = $Path; Read = $Read; Built = $built })
}

function Save-QueuedAssets {
	Invoke-UAssetGUI $writes
	foreach ($write in $writes) {
		# UAssetGUI exits 0 without writing anything when the JSON names an FName that isn't in the name map.
		if (-not (Test-Path $write.Path)) { Write-Error "UAssetGUI wrote no $($write.Path). A name the edit uses may be missing from the name map, or a property it sets from the usmap." }
		if ($write.Built) {
			New-Item -ItemType Directory -Force (Split-Path $write.Built) | Out-Null
			# Copied under a temporary name and renamed, so an interrupted copy leaves no truncated entry.
			foreach ($ext in 'uasset', 'uexp') {
				Copy-Item ($write.Path -replace '\.uasset$', ".$ext") "$($write.Built).$ext.tmp" -Force
				Move-Item "$($write.Built).$ext.tmp" "$($write.Built).$ext" -Force
			}
			continue
		}
		$read = $write.Read
		foreach ($ext in 'uasset', 'uexp') {
			if ((Get-FileHash ($read.Uasset -replace '\.uasset$', ".$ext")).Hash -ne (Get-FileHash ($write.Path -replace '\.uasset$', ".$ext")).Hash) {
				Write-Error "UAssetGUI doesn't round-trip $($read.Uasset -replace '\.uasset$', ".$ext") unchanged."
			}
		}
		# A rename within one drive, so an interrupted build never leaves a truncated entry that later builds read as a hit.
		New-Item -ItemType Directory -Force (Split-Path $read.Cache) | Out-Null
		Move-Item $read.Json $read.Cache -Force
	}
}

function Read-Assets {
	param([string[]] $Packages, [switch] $Parse)
	# A parsed and an unparsed read of one asset give different JSON.
	$kind = if ($Parse) { 'parsed' } else { 'raw' }
	$reads = @(foreach ($package in $Packages) {
		$path = Get-AssetPath $package
		$cache = Join-Path $CacheDir "$path.$kind.json"
		@{ Path = $path; Uasset = Join-Path $work "$path.uasset"; Json = Join-Path $work "$([System.IO.Path]::GetRandomFileName()).json"; Cache = $cache; Hit = Test-Path $cache }
	})
	$misses = @($reads | Where-Object { -not $_.Hit })
	Expand-GameFiles @($misses | ForEach-Object { "$($_.Path).uasset"; "$($_.Path).uexp" }) $work
	Invoke-UAssetGUI @($misses | ForEach-Object { @{ Arguments = @('tojson', $_.Uasset, $_.Json, $engineVersion); Parse = [bool] $Parse } })

	foreach ($read in $reads) {
		if ($read.Hit) {
			Get-Content $read.Cache -Raw | ConvertFrom-Json
			continue
		}
		$data = Get-Content $read.Json -Raw | ConvertFrom-Json
		if ($Parse -and -not @($data.Exports | Where-Object '$type' -notlike 'UAssetAPI.ExportTypes.RawExport,*').Count) { Write-Error "UAssetGUI left every export of $($read.Path) unparsed. The usmap didn't load." }
		# An unedited round trip through UAssetGUI and ConvertTo-Json must reproduce the game's bytes, or the edited asset can't be trusted.
		Save-Asset $data ($read.Json -replace '\.json$', '.uasset') -Parse:$Parse -Read $read
		$data
	}
}

function Get-AssetNames {
	param([string] $Old, [string] $New)
	# A package holds an object named after it, a Blueprint package also its class and class default object.
	$oldName = ($Old -split '/')[-1]
	$newName = ($New -split '/')[-1]
	@{ $Old = $New; $oldName = $newName; "${oldName}_C" = "${newName}_C"; "Default__${oldName}_C" = "Default__${newName}_C" }
}

# ---------------------------------------------------------------- clone
$cloned = [System.Collections.Generic.HashSet[string]]::new()
$clone = Read-EditList 'clone'
$entries = @($clone.PSObject.Properties)
$assets = @(Read-Assets $entries.Value.from)
for ($n = 0; $n -lt $entries.Count; $n++) {
	$entry = $entries[$n]
	$data = $assets[$n]
	$new = $entry.Name
	$source = $entry.Value.from
	$path = Get-AssetPath $new
	if (@($paks.Values | Where-Object { $_.Contains("$path.uasset") }).Count) { Write-Error "$new already exists in the game's paks." }

	$names = Get-AssetNames $source $new
	foreach ($name in $entry.Value.names.PSObject.Properties) {
		if ($data.NameMap -notcontains $name.Name) { Write-Error "$source has no name $($name.Name)." }
		$names[$name.Name] = $name.Value
	}

	# The raw export data refers to names by their index in the name map, so renaming an entry renames every use.
	$data.NameMap = @($data.NameMap | ForEach-Object { $name = $names[$_]; if ($name) { $name } else { $_ } })
	foreach ($object in @($data.Exports) + @($data.Imports)) {
		$name = $names[$object.ObjectName]
		if ($name) { $object.ObjectName = $name }
	}
	# An import's class package and class are names too, and one the name map no longer holds makes UAssetGUI write nothing.
	foreach ($import in $data.Imports) {
		foreach ($field in 'ClassPackage', 'ClassName') {
			$name = $names[$import.$field]
			if ($name) { $import.$field = $name }
		}
	}
	$data.FolderName = $new

	Save-Asset $data (Join-Path $StageDir "$path.uasset")
	$cloned.Add($new) | Out-Null
	Write-Host "  $(($new -split '/')[-1]): copy of $(($source -split '/')[-1])"
}

# ---------------------------------------------------------------- retarget
$retarget = Read-EditList 'retarget'
$stats = Read-EditList 'stats'

# Only the import table and the name map change, so it works on an asset read with or without the usmap.
function Set-Retarget {
	param($Data, [string] $Asset, $Refs)
	$imports = $Data.Imports
	foreach ($ref in $Refs.PSObject.Properties) {
		$old = $ref.Name
		$new = $ref.Value
		if (-not $cloned.Contains($new)) { Find-GamePak "$(Get-AssetPath $new).uasset" | Out-Null }

		$at = @(for ($i = 0; $i -lt $imports.Count; $i++) { if ($imports[$i].ClassName -eq 'Package' -and $imports[$i].ObjectName -eq $old) { $i } })
		if ($at.Count -ne 1) { Write-Error "$Asset doesn't import $old." }
		$outer = -1 - $at[0]

		$names = Get-AssetNames $old $new
		$used = [System.Collections.Generic.List[string]]@($new)

		$imports[$at[0]].ObjectName = $new
		foreach ($import in $imports) {
			if ($import.OuterIndex -eq $outer) {
				$name = $names[$import.ObjectName]
				if (-not $name) { Write-Error "$Asset imports $($import.ObjectName) from $old, which has no counterpart in $new." }
				$import.ObjectName = $name
				$used.Add($name)
			}
			if ($import.ClassPackage -eq $old) {
				$name = $names[$import.ClassName]
				if (-not $name) { Write-Error "$Asset imports an object of class $($import.ClassName) from $old, which has no counterpart in $new." }
				$import.ClassPackage = $new
				$import.ClassName = $name
			}
		}

		foreach ($name in $used) { if ($Data.NameMap -notcontains $name) { $Data.NameMap += $name } }
		Write-Host "  $(($Asset -split '/')[-1]): $(($old -split '/')[-1]) -> $(($new -split '/')[-1])"
	}
}

# Every stage writes the same staged file, so an asset that also has stats or supported edits is retargeted in that stage instead.
$entries = @($retarget.PSObject.Properties | Where-Object { -not $stats.PSObject.Properties[$_.Name] -and -not (Read-EditList 'supported').PSObject.Properties[$_.Name] })
$assets = @(Read-Assets $entries.Name)
for ($n = 0; $n -lt $entries.Count; $n++) {
	Set-Retarget $assets[$n] $entries[$n].Name $entries[$n].Value
	Save-Asset $assets[$n] (Join-Path $StageDir "$(Get-AssetPath $entries[$n].Name).uasset")
}

# ---------------------------------------------------------------- stats
# An item definition's ItemStats entry holds the value and references a stat object exported by the same asset. Only the stat object's class tells entries apart, since their order differs between items.
function Select-StatEntries {
	param($Data, $Entries, [string] $Name)
	$class = "U_${Name}_C"
	@($Entries | Where-Object {
		$config = ($_.Value | Where-Object Name -eq 'StatItemConfig').Value
		$config -gt 0 -and $Data.Imports[-1 - $Data.Exports[$config - 1].ClassIndex].ObjectName -eq $class
	})
}

function Find-Stat {
	param([string] $Name, [switch] $Add)
	$found = Select-StatEntries $data $items $Name
	if ($Add -and -not $found.Count) { return Add-Stat $Name }
	if ($found.Count -ne 1) { Write-Error "$asset has $($found.Count) U_${Name}_C stat entries, expected one." }
	$found[0]
}

# A zero ItemStats entry still shows in game, as 0 or -0, so a stat set to zero has its entry dropped, which reads as no stat like a red dot's Ergonomics.
# The stat object stays exported, unreferenced, since removing an export would renumber every reference after it.
function Remove-Stat {
	param([string] $Name)
	$found = @(Select-StatEntries $data $items $Name)
	if ($found.Count -gt 1) { Write-Error "$asset has $($found.Count) U_${Name}_C stat entries, expected one." }
	if (-not $found.Count) { Write-Host "  $(($asset -split '/')[-1]): no $Name to remove"; return }
	$property = ($exports | Where-Object ObjectName -eq ($asset -split '/')[-1]).Data | Where-Object Name -eq 'ItemStats'
	$kept = @($property.Value | Where-Object { -not [object]::ReferenceEquals($_, $found[0]) })
	# Array elements are named by index.
	for ($i = 0; $i -lt $kept.Count; $i++) { $kept[$i].Name = "$i" }
	$property.Value = $kept
	$script:items = $kept
	Write-Host "  $(($asset -split '/')[-1]): $Name $(($found[0].Value | Where-Object Name -eq 'Value').Value) -> removed"
}

# A definition without a stat has no ItemStats entry for it, not a zero one, e.g. a red dot's Ergonomics.
# The new entry and its stat object copy the definition's Weight ones, which every item carries with the additive shape Ergonomics has too. A stat with another shape (e.g. SightingRange's Base) needs its own source.
function Add-Stat {
	param([string] $Name)
	if ($Name -ne 'Ergonomics') { Write-Error "$asset has no $Name stat entry, and only Ergonomics can be added." }
	$class = "U_${Name}_C"
	$copy = { param($Object) $Object | ConvertTo-Json -Depth 100 | ConvertFrom-Json }
	$weight = Find-Stat 'Weight'
	$source = $exports[($weight.Value | Where-Object Name -eq 'StatItemConfig').Value - 1]
	$sourceClass = $data.Imports[-1 - $source.ClassIndex]
	$sourcePackage = $data.Imports[-1 - $sourceClass.OuterIndex]
	# Every stat class lives next to U_Weight.
	$package = ($sourcePackage.ObjectName -replace '/[^/]+$', '') + "/U_$Name"
	Find-GamePak "$(Get-AssetPath $package).uasset" | Out-Null

	$import = & $copy $sourcePackage
	$import.ObjectName = $package
	$data.Imports = @($data.Imports) + $import
	$packageIndex = -$data.Imports.Count
	$import = & $copy $sourceClass
	$import.ObjectName = $class
	$import.OuterIndex = $packageIndex
	$data.Imports = @($data.Imports) + $import
	$classIndex = -$data.Imports.Count
	$import = & $copy $data.Imports[-1 - $source.TemplateIndex]
	$import.ObjectName = "Default__$class"
	$import.OuterIndex = $packageIndex
	$import.ClassPackage = $package
	$import.ClassName = $class
	$data.Imports = @($data.Imports) + $import
	$templateIndex = -$data.Imports.Count
	foreach ($name in $package, $class, "Default__$class") { if ($data.NameMap -notcontains $name) { $data.NameMap += $name } }

	# The stat object keeps every value of its class's default object, so it has no properties of its own.
	$export = & $copy $source
	$export.ObjectName = "${class}_0"
	$export.ClassIndex = $classIndex
	$export.TemplateIndex = $templateIndex
	$export.Data = @()
	$export.SerializationBeforeCreateDependencies = @($classIndex, $templateIndex)
	$data.Exports = @($data.Exports) + $export
	$script:exports = $data.Exports
	$data.DependsMap = @($data.DependsMap) + , @()
	$data.Generations[0].ExportCount = $data.Exports.Count
	$data.Generations[0].NameCount = $data.NameMap.Count
	# A definition is created after the subobjects its ItemStats reference.
	$definition = $exports[$export.OuterIndex - 1]
	$definition.CreateBeforeSerializationDependencies = @($definition.CreateBeforeSerializationDependencies) + $exports.Count

	$entry = & $copy $weight
	($entry.Value | Where-Object Name -eq 'StatItemConfig').Value = $exports.Count
	($entry.Value | Where-Object Name -eq 'Value').Value = 0
	$property = $definition.Data | Where-Object Name -eq 'ItemStats'
	# Array elements are named by index.
	$entry.Name = "$(@($property.Value).Count)"
	$property.Value = @($property.Value) + $entry
	$script:items = @($property.Value)
	Write-Host "  $(($asset -split '/')[-1]): added $class"
	$entry
}

# A stat that carries an effect, e.g. a food item's StaminaBoost, is copied whole from another item definition: its ItemStats entry, its stat object and every export under that, the effect included.
# The copies keep the source's values, so later edits of the same entry start from them. Each import they reference is matched in the asset's own import table or appended to it.
function Copy-Stat {
	param([string] $Name, [string] $From)
	if ((Select-StatEntries $data $items $Name).Count) { Write-Error "$asset already has a U_${Name}_C stat entry to copy over from $From." }
	$source = @(Read-Assets $From -Parse)[0]
	$at = @(for ($i = 0; $i -lt $source.Exports.Count; $i++) { if ($source.Exports[$i].ObjectName -eq ($From -split '/')[-1]) { $i + 1 } })
	if ($at.Count -ne 1) { Write-Error "$From has no item definition export." }
	$sourceDefinitionIndex = [int] $at[0]
	$sourceEntry = @(Select-StatEntries $source @(($source.Exports[$sourceDefinitionIndex - 1].Data | Where-Object Name -eq 'ItemStats').Value) $Name)
	if ($sourceEntry.Count -ne 1) { Write-Error "$From has $($sourceEntry.Count) U_${Name}_C stat entries, expected one." }
	$copy = { param($Object) $Object | ConvertTo-Json -Depth 100 | ConvertFrom-Json }
	# A name with a numeric suffix is stored as its base and a number, e.g. U_StaminaBuff_C_2.
	$addName = { param($Value) $base = $Value -replace '_(0|[1-9]\d*)$', ''; if ($data.NameMap -notcontains $base) { $data.NameMap += $base } }

	# The stat object and its subobjects, kept in the source's order.
	# Hashtable keys are typed, and JSON numbers read as Int64, so every index is cast to int.
	$root = [int] ($sourceEntry[0].Value | Where-Object Name -eq 'StatItemConfig').Value
	$picked = [System.Collections.Generic.List[int]]@($root)
	for ($i = 0; $i -lt $picked.Count; $i++) {
		for ($k = 1; $k -le $source.Exports.Count; $k++) { if ($source.Exports[$k - 1].OuterIndex -eq $picked[$i]) { $picked.Add($k) } }
	}
	$picked = @($picked | Sort-Object)
	$definitionIndex = [int] @(for ($i = 0; $i -lt $exports.Count; $i++) { if ($exports[$i].ObjectName -eq ($asset -split '/')[-1]) { $i + 1 } })[0]
	$exportMap = @{ $sourceDefinitionIndex = $definitionIndex }
	for ($i = 0; $i -lt $picked.Count; $i++) { $exportMap[$picked[$i]] = $exports.Count + 1 + $i }

	$importMap = @{}
	function Get-Import {
		param([int] $Index)
		if ($importMap.Contains($Index)) { return $importMap[$Index] }
		$import = $source.Imports[-1 - $Index]
		$outer = if ($import.OuterIndex) { Get-Import $import.OuterIndex } else { 0 }
		$imports = $data.Imports
		$at = @(for ($i = 0; $i -lt $imports.Count; $i++) { $m = $imports[$i]; if ($m.ObjectName -eq $import.ObjectName -and $m.ClassName -eq $import.ClassName -and $m.ClassPackage -eq $import.ClassPackage -and $m.OuterIndex -eq $outer) { $i } })
		if ($at.Count) {
			$result = -1 - $at[0]
		} else {
			$new = & $copy $import
			$new.OuterIndex = $outer
			$data.Imports = @($data.Imports) + $new
			$result = -$data.Imports.Count
			foreach ($value in $new.ObjectName, $new.ClassName, $new.ClassPackage) { & $addName $value }
		}
		$importMap[$Index] = $result
		$result
	}
	function Get-Ref {
		param([int] $Index)
		if ($Index -lt 0) { return Get-Import $Index }
		if ($Index -eq 0) { return 0 }
		if (-not $exportMap.Contains($Index)) { Write-Error "$From's $Name stat references export $Index, which is neither its definition nor under its stat object." }
		$exportMap[$Index]
	}
	function Set-Refs {
		param($Property)
		if ($Property.'$type' -like 'UAssetAPI.PropertyTypes.Objects.ObjectPropertyData,*') { $Property.Value = Get-Ref $Property.Value }
		elseif ($Property.Value -is [array]) { foreach ($inner in $Property.Value) { if ($inner.'$type') { Set-Refs $inner } } }
	}

	foreach ($index in $picked) {
		$export = & $copy $source.Exports[$index - 1]
		foreach ($field in 'ClassIndex', 'TemplateIndex', 'OuterIndex', 'SuperIndex') { $export.$field = Get-Ref $export.$field }
		foreach ($field in 'SerializationBeforeSerializationDependencies', 'CreateBeforeSerializationDependencies', 'SerializationBeforeCreateDependencies', 'CreateBeforeCreateDependencies') {
			$export.$field = @($export.$field | ForEach-Object { Get-Ref $_ })
		}
		foreach ($property in $export.Data) {
			Set-Refs $property
			foreach ($value in Get-NameValues $property) { & $addName $value }
		}
		& $addName $export.ObjectName
		$data.Exports = @($data.Exports) + $export
		$data.DependsMap = @($data.DependsMap) + , @()
	}
	$script:exports = $data.Exports
	$data.Generations[0].ExportCount = $data.Exports.Count
	$data.Generations[0].NameCount = $data.NameMap.Count
	# A definition is created after the subobjects its ItemStats reference.
	$definition = $exports[$definitionIndex - 1]
	$definition.CreateBeforeSerializationDependencies = @($definition.CreateBeforeSerializationDependencies) + $exportMap[$root]

	$entry = & $copy $sourceEntry[0]
	($entry.Value | Where-Object Name -eq 'StatItemConfig').Value = $exportMap[$root]
	$property = $definition.Data | Where-Object Name -eq 'ItemStats'
	# Array elements are named by index.
	$entry.Name = "$(@($property.Value).Count)"
	$property.Value = @($property.Value) + $entry
	$script:items = @($property.Value)
	Write-Host "  $(($asset -split '/')[-1]): copied U_${Name}_C from $(($From -split '/')[-1])"
}

# Some values aren't ItemStats values. They live on the effect object that the stat object's StatEffect points at, exported by the same asset.
function Find-StatEffect {
	param([string] $Name)
	$config = ((Find-Stat $Name).Value | Where-Object Name -eq 'StatItemConfig').Value
	$effect = ($exports[$config - 1].Data | Where-Object Name -eq 'StatEffect').Value
	if ($effect -le 0) { Write-Error "$asset's $Name stat has no effect in the asset." }
	$exports[$effect - 1]
}

# An effect that keeps its template's or class's value has none in the asset. A struct override replaces the whole inherited struct, so the template's property is copied in first.
function Get-EffectProperty {
	param($Effect, [string] $Stat, [string] $Name)
	$property = @($Effect.Data | Where-Object Name -eq $Name)
	if ($property.Count) { return $property[0] }
	if ($Effect.TemplateIndex -ge 0) { Write-Error "$asset's $Stat effect has no imported template." }
	# The template is the effect's counterpart under an object of another package, e.g. the stat class's default object.
	$import = $data.Imports[-1 - $Effect.TemplateIndex]
	$owner = $data.Imports[-1 - $import.OuterIndex]
	$package = $owner
	while ($package.OuterIndex) { $package = $data.Imports[-1 - $package.OuterIndex] }
	$source = @(Read-Assets $package.ObjectName -Parse)[0]
	$template = @($source.Exports | Where-Object { $_.ObjectName -eq $import.ObjectName -and $_.OuterIndex -gt 0 -and $source.Exports[$_.OuterIndex - 1].ObjectName -eq $owner.ObjectName })
	if ($template.Count -ne 1) { Write-Error "$($package.ObjectName) has no $($owner.ObjectName).$($import.ObjectName)." }
	$property = @($template[0].Data | Where-Object Name -eq $Name)
	# A template that keeps its class's value has none either, e.g. misprinted condensed milk's heal Amount, so the effect class's default object holds it.
	if (-not $property.Count) {
		$class = $data.Imports[-1 - $Effect.ClassIndex]
		$classPackage = $data.Imports[-1 - $class.OuterIndex].ObjectName
		$default = @(@(Read-Assets $classPackage -Parse)[0].Exports | Where-Object ObjectName -eq "Default__$($class.ObjectName)")
		$property = @($default.Data | Where-Object Name -eq $Name)
	}
	if ($property.Count -ne 1) { Write-Error "$asset's $Stat effect inherits no $Name from $($package.ObjectName) or its class." }
	# UAssetAPI writes unversioned properties in schema order, so appending is safe.
	$Effect.Data = @($Effect.Data) + $property
	foreach ($name in Get-NameValues $property[0]) { if ($data.NameMap -notcontains $name) { $data.NameMap += $name } }
	$property[0]
}

# Unversioned exports serialize property names by schema position, but FName values by name map index.
function Get-NameValues {
	param($Property)
	if ($Property.'$type' -like 'UAssetAPI.PropertyTypes.Objects.NamePropertyData,*') { $Property.Value }
	elseif ($Property.Value -is [array]) { foreach ($inner in $Property.Value) { Get-NameValues $inner } }
}

# ---------------------------------------------------------------- supported
$supported = Read-EditList 'supported'

# The tags a list class's default object holds in the game's copy.
function Get-ListTags {
	param([string] $Package)
	$source = @(Read-Assets $Package -Parse)[0]
	$name = "Default__$(($Package -split '/')[-1])_C"
	$property = @(@($source.Exports | Where-Object ObjectName -eq $name).Data | Where-Object Name -eq 'SupportedItems')
	if ($property.Count -ne 1) { Write-Error "$Package has no SupportedItems on $name." }
	@(@($property[0].Value | Where-Object '$type' -like 'UAssetAPI.PropertyTypes.Structs.GameplayTagContainerPropertyData,*').Value)
}

# Changes the tags a supported-items object holds. An edit names either that object (a list class's default object, e.g. Default__UISI_Muzzle_556_C) or a slot (e.g. U_Muzzle_C_0), whose SupportedItems references the object.
# With child, the edit sets a slot's own ChildSupportedItems instead, the filter on what an attached item may hold, e.g. which rounds a mag in a mag well may carry.
# The edit starts from the object's current tags, or from another list class's with from, then applies keep, remove (both take wildcards) and add, so a game patch that changes a list still reaches the result.
function Set-Supported {
	param($Data, [string] $Asset, $Edits)
	$exports = $Data.Exports
	foreach ($edit in $Edits.PSObject.Properties) {
		$keys = @($edit.Value.PSObject.Properties.Name)
		$unknown = @($keys | Where-Object { $_ -notin 'unlink', 'child', 'from', 'keep', 'remove', 'add' })
		if ($unknown.Count) { Write-Error "$Asset's $($edit.Name) edit has unknown keys: $($unknown -join ', '). Expected unlink, or child, from, keep, remove and add." }
		if ('unlink' -in $keys -and $keys.Count -gt 1) { Write-Error "$Asset's $($edit.Name) edit combines unlink with tag edits." }
		$name = if ($edit.Value.child) { 'ChildSupportedItems' } else { 'SupportedItems' }
		$at = @(for ($i = 0; $i -lt $exports.Count; $i++) { if ($exports[$i].ObjectName -eq $edit.Name) { $i } })
		if ($at.Count -ne 1) { Write-Error "$Asset has $($at.Count) exports named $($edit.Name), expected one." }
		$target = $exports[$at[0]]
		$property = @($target.Data | Where-Object Name -eq $name)

		# unlink drops a slot's references to supported-items objects of the named list classes, e.g. UISI_Muzzle_556.
		if ($edit.Value.unlink) {
			if (-not $property.Count -or $property[0].'$type' -notlike 'UAssetAPI.PropertyTypes.Objects.ArrayPropertyData,*') { Write-Error "$Asset's $($edit.Name) is not a slot with its own SupportedItems." }
			$drop = @($edit.Value.unlink | ForEach-Object { "$_`_C" })
			$before = @($property[0].Value)
			$kept = @($before | Where-Object { $ref = [int] $_.Value; $class = if ($ref -gt 0) { $Data.Imports[-1 - $exports[$ref - 1].ClassIndex].ObjectName } else { $Data.Imports[-1 - $ref].ObjectName -replace '^Default__', '' }; $class -notin $drop })
			if ($kept.Count -eq $before.Count) { Write-Error "$Asset's $($edit.Name) references none of $($edit.Value.unlink -join ', ')." }
			# Array elements are named by index.
			for ($i = 0; $i -lt $kept.Count; $i++) { $kept[$i].Name = "$i" }
			$property[0].Value = $kept
			Write-Host "  $(($Asset -split '/')[-1]).$($edit.Name): unlinked $($edit.Value.unlink -join ', ')"
			continue
		}
		if ($property.Count -and $property[0].'$type' -like 'UAssetAPI.PropertyTypes.Objects.ArrayPropertyData,*') {
			$refs = @($property[0].Value | ForEach-Object Value)
			if ($refs.Count -ne 1 -or $refs[0] -le 0) { Write-Error "$Asset's $($edit.Name) references $($refs.Count) supported-items objects, expected one of its own." }
			$target = $exports[$refs[0] - 1]
			$property = @($target.Data | Where-Object Name -eq 'SupportedItems')
		}
		if (-not $property.Count) {
			# An object that keeps its class's list has none of its own, so the class default object's is copied in first.
			$class = $Data.Imports[-1 - $target.ClassIndex]
			$package = $Data.Imports[-1 - $class.OuterIndex].ObjectName
			$source = @(Read-Assets $package -Parse)[0]
			$template = @(@($source.Exports | Where-Object ObjectName -eq "Default__$($class.ObjectName)").Data | Where-Object Name -eq $name)
			if ($template.Count -ne 1) { Write-Error "$package has no $name on Default__$($class.ObjectName)." }
			$property = @($template[0] | ConvertTo-Json -Depth 20 | ConvertFrom-Json)
			# UAssetAPI writes unversioned properties in schema order, so appending is safe.
			$target.Data = @($target.Data) + $property
		}
		$container = @($property[0].Value | Where-Object '$type' -like 'UAssetAPI.PropertyTypes.Structs.GameplayTagContainerPropertyData,*')
		if ($container.Count -ne 1) { Write-Error "$Asset's $($edit.Name) has no tag container." }
		$old = @($container[0].Value)
		$tags = if ($edit.Value.from) { Get-ListTags $edit.Value.from } else { $old }
		if ($edit.Value.keep) { $tags = @($tags | Where-Object { $t = $_; @($edit.Value.keep | Where-Object { $t -like $_ }).Count }) }
		if ($edit.Value.remove) { $tags = @($tags | Where-Object { $t = $_; -not @($edit.Value.remove | Where-Object { $t -like $_ }).Count }) }
		$tags = @(@($tags) + @($edit.Value.add | Where-Object { $_ }) | Select-Object -Unique)
		if (-not $tags.Count) { Write-Error "$Asset's $($edit.Name) edit leaves no tags. Use unlink to empty a slot." }
		$container[0].Value = $tags
		foreach ($tag in $tags) { if ($Data.NameMap -notcontains $tag) { $Data.NameMap += $tag } }
		$short = { param($list) (@($list | ForEach-Object { ($_ -split '\.')[-1] }) -join ', ') }
		Write-Host "  $(($Asset -split '/')[-1]).$($edit.Name): [$(& $short $old)] -> [$(& $short $tags)]"
	}
}

# ---------------------------------------------------------------- stats (and supported on the same assets)
# Both stages write the same staged file, so an asset in both gets its supported edits here.
$entries = @($stats.PSObject.Properties)
$assets = @(Read-Assets $entries.Name -Parse)
for ($n = 0; $n -lt $entries.Count; $n++) {
	$entry = $entries[$n]
	$asset = $entry.Name
	$data = $assets[$n]
	$exports = $data.Exports
	$definition = @($exports | Where-Object ObjectName -eq ($asset -split '/')[-1])
	if ($definition.Count -ne 1) { Write-Error "$asset has no item definition export." }
	$items = @(($definition[0].Data | Where-Object Name -eq 'ItemStats').Value)

	# <Stat>From copies the stat from another definition before the retarget, which may point the copy's imports elsewhere.
	foreach ($stat in @($entry.Value.PSObject.Properties | Where-Object Name -like '*From')) { Copy-Stat ($stat.Name -replace 'From$', '') $stat.Value }
	if ($retarget.PSObject.Properties[$asset]) { Set-Retarget $data $asset $retarget.$asset }
	if ($supported.PSObject.Properties[$asset]) { Set-Supported $data $asset $supported.$asset }

	foreach ($stat in @($entry.Value.PSObject.Properties | Where-Object Name -notlike '*From')) {
		$kind = 'Float'
		if ($stat.Name -eq 'StaminaIdentifier') {
			# The stamina component the StaminaBoost effect influences is looked up by this tag, e.g. Character.Attributes.Stamina.Arm instead of Body.
			if ((Find-Tag $stat.Value).Count -ne 1) { Write-Error "$asset's StaminaIdentifier $($stat.Value) is not in the game's tag list." }
			$kind = 'Name'
			$identifier = Get-EffectProperty (Find-StatEffect 'StaminaBoost') 'StaminaBoost' 'Stamina Identifier'
			$property = @($identifier.Value | Where-Object Name -eq 'TagName')
			if ($data.NameMap -notcontains $stat.Value) { $data.NameMap += $stat.Value }
		} elseif ($stat.Name -eq 'BleedingChance') {
			$property = @((Find-StatEffect 'ChanceToWound').Data | Where-Object Name -eq 'BleedingChance')
		} elseif ($stat.Name -in 'RecoverMultiplier', 'DrainMultiplier') {
			# Stamina multipliers live in the Influence struct of the StaminaBoost stat's effect.
			$influence = Get-EffectProperty (Find-StatEffect 'StaminaBoost') 'StaminaBoost' 'Influence'
			$property = @($influence.Value | Where-Object Name -eq $stat.Name)
		} elseif ($stat.Name -eq 'StaminaDuration') {
			$property = @(Get-EffectProperty (Find-StatEffect 'StaminaBoost') 'StaminaBoost' 'DurationMagnitude')
		} elseif ($stat.Name -in 'HealAmount', 'HealDuration') {
			# The HealOverTime stat's effect heals Amount in total over DurationMagnitude seconds, so a shorter duration keeps the total.
			$name = if ($stat.Name -eq 'HealAmount') { 'Amount' } else { 'DurationMagnitude' }
			$property = @(Get-EffectProperty (Find-StatEffect 'HealOverTime') 'HealOverTime' $name)
		} elseif ($stat.Value -eq 0) {
			Remove-Stat $stat.Name
			continue
		} else {
			$property = @((Find-Stat $stat.Name -Add).Value | Where-Object Name -eq 'Value')
		}
		if ($property.Count -ne 1 -or $property[0].'$type' -notlike "UAssetAPI.PropertyTypes.Objects.${kind}PropertyData,*") { Write-Error "$asset's $($stat.Name) has no $($kind.ToLower()) value." }

		$old = $property[0].Value
		$isFloat = $kind -eq 'Float'
		$property[0].Value = if ($isFloat) { [double] $stat.Value } else { [string] $stat.Value }
		# An unversioned property flagged zero is left out of the export, so a value that stops or starts being zero flips the flag.
		$property[0].IsZero = $isFloat -and $stat.Value -eq 0
		Write-Host "  $(($asset -split '/')[-1]): $($stat.Name) $old -> $($stat.Value)"
	}

	Save-Asset $data (Join-Path $StageDir "$(Get-AssetPath $asset).uasset") -Parse
}

$entries = @($supported.PSObject.Properties | Where-Object { -not $stats.PSObject.Properties[$_.Name] })
$assets = @(Read-Assets $entries.Name -Parse)
for ($n = 0; $n -lt $entries.Count; $n++) {
	if ($retarget.PSObject.Properties[$entries[$n].Name]) { Set-Retarget $assets[$n] $entries[$n].Name $retarget.($entries[$n].Name) }
	Set-Supported $assets[$n] $entries[$n].Name $entries[$n].Value
	Save-Asset $assets[$n] (Join-Path $StageDir "$(Get-AssetPath $entries[$n].Name).uasset") -Parse
}

# ---------------------------------------------------------------- containers
# Turns an item into a container item, e.g. the IFAK into a medical pouch. The staged asset is a copy of a container item definition (from, e.g. ID_Medical_Case), which already has every export a container needs: its grid, its supported-items instance, its open contexts and its widget. So no export is added or removed.
# The copy takes the item's identity: package and export name, tag, item class, appearance, footprint, loot chances and weight. Everything else on the item is dropped, e.g. its use context and its uses and treatment stats.
$entries = @($containers.PSObject.Properties)
foreach ($entry in $entries) {
	foreach ($list in 'clone', 'retarget', 'stats', 'supported', 'loadouts', 'loot', 'materials', 'defaults') {
		if ((Read-EditList $list).PSObject.Properties[$entry.Name]) { Write-Error "$($entry.Name) is listed in containers.json and $list.json." }
	}
	$unknown = @($entry.Value.PSObject.Properties.Name | Where-Object { $_ -notin 'from', 'size', 'supported', 'description' })
	if ($unknown.Count) { Write-Error "$($entry.Name) in containers.json has unknown keys: $($unknown -join ', '). Expected from, size, supported and description." }
	if (@($entry.Value.size).Count -ne 2) { Write-Error "$($entry.Name) in containers.json has no size [width, height]." }
}
$originals = @(Read-Assets $entries.Name -Parse)
$fromList = @($entries | ForEach-Object { $_.Value.from } | Select-Object -Unique)
$fromAssets = @(Read-Assets $fromList -Parse)
# Kept as JSON, so each entry edits its own copy of a template it may share.
$templates = @{}
for ($i = 0; $i -lt $fromList.Count; $i++) { $templates[$fromList[$i]] = $fromAssets[$i] | ConvertTo-Json -Depth 100 }

# The definition's ItemStats entry whose stat object is a U_Weight_C.
function Find-Weight {
	param($Data, $Definition, [string] $Asset)
	$found = @(@(($Definition.Data | Where-Object Name -eq 'ItemStats').Value) | Where-Object {
		$config = ($_.Value | Where-Object Name -eq 'StatItemConfig').Value
		$config -gt 0 -and $Data.Imports[-1 - $Data.Exports[$config - 1].ClassIndex].ObjectName -eq 'U_Weight_C'
	})
	if ($found.Count -ne 1) { Write-Error "$Asset has $($found.Count) U_Weight_C stat entries, expected one." }
	$found[0].Value | Where-Object Name -eq 'Value'
}

for ($n = 0; $n -lt $entries.Count; $n++) {
	$entry = $entries[$n]
	$asset = $entry.Name
	$spec = $entry.Value
	$item = $originals[$n]
	$data = $templates[$spec.from] | ConvertFrom-Json
	$itemName = ($asset -split '/')[-1]
	$fromName = ($spec.from -split '/')[-1]
	$definition = @($data.Exports | Where-Object ObjectName -eq $fromName)
	$original = @($item.Exports | Where-Object ObjectName -eq $itemName)
	if ($definition.Count -ne 1) { Write-Error "$($spec.from) has no item definition export." }
	if ($original.Count -ne 1) { Write-Error "$asset has no item definition export." }
	$definition = $definition[0]
	$original = $original[0]
	$grids = @(($definition.Data | Where-Object Name -eq 'ItemContainers').Value)
	if ($grids.Count -ne 1 -or $grids[0].Value -le 0) { Write-Error "$($spec.from) has $($grids.Count) grids, expected one of its own." }
	$grid = $data.Exports[$grids[0].Value - 1]

	# The template's preload imports of its item class's default object (inventory, pickup and mesh components) are renamed to the item class's. The item must import the same ones, or they wouldn't resolve.
	$classOf = { param($Data, $Definition) $class = ($Definition.Data | Where-Object Name -eq 'ItemClass').Value; if ($class -ge 0) { Write-Error "$($Definition.ObjectName) imports no ItemClass." }; $Data.Imports[-1 - $Data.Imports[-1 - $class].OuterIndex].ObjectName }
	$itemClass = & $classOf $item $original
	Set-Retarget $data $asset ([pscustomobject]@{ (& $classOf $data $definition) = $itemClass })
	$own = [System.Collections.Generic.HashSet[string]]@($item.Imports | ForEach-Object { "$($_.ClassName) $($_.ObjectName)" })
	foreach ($import in $data.Imports) {
		$top = $import
		while ($top.OuterIndex) { $top = $data.Imports[-1 - $top.OuterIndex] }
		if ($top -ne $import -and $top.ObjectName -eq $itemClass -and -not $own.Contains("$($import.ClassName) $($import.ObjectName)")) { Write-Error "$asset doesn't import $($import.ObjectName) ($($import.ClassName)) from $itemClass, which $($spec.from) imports from its own item class." }
	}

	$names = @{ $spec.from = $asset; $fromName = $itemName }
	$data.NameMap = @($data.NameMap | ForEach-Object { if ($names.ContainsKey($_)) { $names[$_] } else { $_ } })
	$definition.ObjectName = $itemName
	$data.FolderName = $asset

	# UAssetAPI writes unversioned properties in schema order, so a carried property can be appended.
	$copy = { param($Object) $Object | ConvertTo-Json -Depth 100 | ConvertFrom-Json }
	$carried = [System.Collections.Generic.List[object]]::new()
	foreach ($name in 'ItemIdentifier', 'ItemAppearance', 'ItemRandomParams') {
		$property = @($original.Data | Where-Object Name -eq $name | ForEach-Object { & $copy $_ })
		if (-not $property.Count -and $name -ne 'ItemRandomParams') { Write-Error "$asset has no $name." }
		$definition.Data = @(@($definition.Data | Where-Object Name -ne $name) + $property)
		$carried.AddRange($property)
	}
	# An item without a footprint override is 1 x 1.
	$properties = @($definition.Data | Where-Object Name -eq 'ItemProperties')
	if ($properties.Count -ne 1) { Write-Error "$($spec.from) has no ItemProperties." }
	$dimensions = @(@(($original.Data | Where-Object Name -eq 'ItemProperties').Value) | Where-Object Name -eq 'DefaultDimensions' | ForEach-Object { & $copy $_ })
	$properties[0].Value = @(@($properties[0].Value | Where-Object Name -ne 'DefaultDimensions') + $dimensions)
	$carried.AddRange($dimensions)

	$weight = Find-Weight $data $definition $spec.from
	$itemWeight = Find-Weight $item $original $asset
	$weight.Value = $itemWeight.Value
	$weight.IsZero = $itemWeight.IsZero

	# fromjson silently writes nothing when a carried FName, e.g. the tag or the icon path, is missing from the name map.
	$text = $carried | ConvertTo-Json -Depth 100
	foreach ($name in $item.NameMap) { if ($data.NameMap -notcontains $name -and $text.Contains("`"$name`"")) { $data.NameMap += $name } }

	if ($spec.description) {
		$description = @(@(($definition.Data | Where-Object Name -eq 'ItemAppearance').Value) | Where-Object Name -eq 'Description')
		if ($description.Count -ne 1) { Write-Error "$asset has no Description." }
		# Culture invariant, as ID_MFAK's own: a localized text would show its translation under the old key.
		$description[0].Flags = 'CultureInvariant'
		$description[0].HistoryType = 'None'
		$description[0].Namespace = $null
		$description[0].CultureInvariantString = $spec.description
		$description[0].Value = $null
	}

	$size = @(($grid.Data | Where-Object Name -eq 'ContainerSize').Value)
	if ($size.Count -ne 1) { Write-Error "$($spec.from)'s grid has no ContainerSize of its own." }
	$size[0].Value.X = [double] $spec.size[0]
	$size[0].Value.Y = [double] $spec.size[1]

	if ($spec.supported) {
		$refs = @(@(($grid.Data | Where-Object Name -eq 'SupportedItems').Value) | ForEach-Object Value)
		if ($refs.Count -ne 1 -or $refs[0] -le 0) { Write-Error "$($spec.from)'s grid references $($refs.Count) supported-items objects, expected one of its own." }
		Set-Supported $data $asset ([pscustomobject]@{ $data.Exports[$refs[0] - 1].ObjectName = $spec.supported })
	}

	$path = Join-Path $StageDir "$(Get-AssetPath $asset).uasset"
	Save-Asset $data $path -Parse
	$standardOnly.AddRange([string[]]@($path, ($path -replace '\.uasset$', '.uexp')))
	Write-Host "  ${itemName}: container from $fromName, $($spec.size[0]) x $($spec.size[1])"
}

# ---------------------------------------------------------------- presets
# A loadout or loot container preset fills each of its ContainerSlots from the LootGenerationSettings object the slot references, exported by the same asset.
function Get-SlotSettings {
	param($Data, [string] $Asset)
	$preset = @($Data.Exports | Where-Object ObjectName -eq ($Asset -split '/')[-1])
	if ($preset.Count -ne 1) { Write-Error "$Asset has no preset export." }
	foreach ($slot in @(($preset[0].Data | Where-Object Name -eq 'ContainerSlots').Value)) {
		$settings = ($slot.Value | Where-Object Name -eq 'LootSettings').Value
		if ($settings -gt 0) { $Data.Exports[$settings - 1] }
	}
}

# ---------------------------------------------------------------- loadouts
# An NPC preset rolls its weapon from the one slot whose ItemTypeSpawnWeights map weapon tags to weights. The preset's listed weapons replace that map whole.
# Tags are checked against the game's tag list with this mod's own reclass applied. A mod without reclass.json names vanilla tags, which another mod's tag redirects remap at load.
$loadouts = Read-EditList 'loadouts'
$entries = @($loadouts.PSObject.Properties)
$assets = @(Read-Assets $entries.Name -Parse)
for ($n = 0; $n -lt $entries.Count; $n++) {
	$entry = $entries[$n]
	$asset = $entry.Name
	if ($retarget.PSObject.Properties[$asset] -or $stats.PSObject.Properties[$asset] -or $supported.PSObject.Properties[$asset]) { Write-Error "$asset is listed in loadouts.json and another stage." }
	$weapons = @($entry.Value.PSObject.Properties)
	if (-not $weapons.Count) { Write-Error "$asset lists no weapons in loadouts.json." }

	$data = $assets[$n]
	$pools = @(foreach ($settings in Get-SlotSettings $data $asset) {
		$weights = @($settings.Data | Where-Object Name -eq 'ItemTypeSpawnWeights')
		if (-not $weights.Count -or -not $weights[0].Value.Count) { continue }
		$keys = @($weights[0].Value | ForEach-Object { ($_[0].Value | Where-Object Name -eq 'TagName').Value })
		if (-not @($keys | Where-Object { -not "$_".StartsWith("$weaponsTag.") }).Count) { $weights[0] }
	})
	if ($pools.Count -ne 1) { Write-Error "$asset has $($pools.Count) weapon pools, expected one." }
	$pool = $pools[0]

	$template = $pool.Value[0] | ConvertTo-Json -Depth 100
	$pool.Value = @(foreach ($weapon in $weapons) {
		$tag = "$weaponsTag.$($weapon.Name)"
		if ((Find-Tag $tag).Count -ne 1) { Write-Error "$tag in loadouts.json is not in the staged tag list." }
		if ($data.NameMap -notcontains $tag) { $data.NameMap += $tag }
		$pair = $template | ConvertFrom-Json
		($pair[0].Value | Where-Object Name -eq 'TagName').Value = $tag
		$pair[1].Value = [double] $weapon.Value
		$pair[1].IsZero = $weapon.Value -eq 0
		# A bare pair would be unrolled into the outer array.
		, $pair
	})

	Save-Asset $data (Join-Path $StageDir "$(Get-AssetPath $asset).uasset") -Parse
	$total = ($weapons | Measure-Object Value -Sum).Sum
	Write-Host "  $(($asset -split '/')[-1]): $(($weapons | ForEach-Object { '{0} {1:0.#}%' -f $_.Name, (100 * $_.Value / $total) }) -join ', ')"
}

# ---------------------------------------------------------------- loot
# A loot container rolls its contents from the loot settings of its one slot. A listed int or bool field is set, a listed map field has the value of each listed key set.
# An int or bool field at its class default is absent from the asset, so it is written in, typed by its JSON value.
# Only keys the preset already has are set, since a new key would need its tag added to the name map.
$loot = Read-EditList 'loot'
$entries = @($loot.PSObject.Properties)
$assets = @(Read-Assets $entries.Name -Parse)
for ($n = 0; $n -lt $entries.Count; $n++) {
	$entry = $entries[$n]
	$asset = $entry.Name
	$name = ($asset -split '/')[-1]
	if ($retarget.PSObject.Properties[$asset] -or $stats.PSObject.Properties[$asset] -or $supported.PSObject.Properties[$asset] -or $loadouts.PSObject.Properties[$asset]) { Write-Error "$asset is listed in loot.json and another stage." }

	$data = $assets[$n]
	$settings = @(Get-SlotSettings $data $asset)
	if ($settings.Count -ne 1) { Write-Error "$asset has $($settings.Count) slots with loot settings, expected one." }
	$settings = $settings[0]

	foreach ($field in $entry.Value.PSObject.Properties) {
		$property = @($settings.Data | Where-Object Name -eq $field.Name)
		if (-not $property.Count -and ($field.Value -is [bool] -or $field.Value -is [long])) {
			$bool = $field.Value -is [bool]
			$property = @([pscustomobject]@{ '$type' = "UAssetAPI.PropertyTypes.Objects.$(if ($bool) { 'Bool' } else { 'Int' })PropertyData, UAssetAPI"; Name = $field.Name; ArrayIndex = 0; PropertyGuid = $null; IsZero = $true; PropertyTagFlags = 'None'; PropertyTypeName = $null; PropertyTagExtensions = 'NoExtension'; Value = if ($bool) { $false } else { 0 } })
			$settings.Data = @($settings.Data) + $property
			if ($data.NameMap -notcontains $field.Name) { $data.NameMap += $field.Name }
		}
		if ($property.Count -ne 1) { Write-Error "$asset has no $($field.Name) loot setting." }
		$property = $property[0]

		switch -Wildcard ($property.'$type') {
			{ $_ -like 'UAssetAPI.PropertyTypes.Objects.IntPropertyData,*' -or $_ -like 'UAssetAPI.PropertyTypes.Objects.BoolPropertyData,*' } {
				$old = $property.Value
				$property.Value = if ($field.Value -is [bool]) { $field.Value } else { [int] $field.Value }
				$property.IsZero = -not $field.Value
				Write-Host "  ${name}: $($field.Name) $old -> $($field.Value)"
			}
			'UAssetAPI.PropertyTypes.Objects.MapPropertyData,*' {
				foreach ($key in $field.Value.PSObject.Properties) {
					$value = $null
					foreach ($pair in $property.Value) {
						if (($pair[0].Value | Where-Object Name -eq 'TagName').Value -eq $key.Name) { $value = $pair[1] }
					}
					if (-not $value) { Write-Error "$asset's $($field.Name) has no $($key.Name) key." }

					if ($value.'$type' -like 'UAssetAPI.PropertyTypes.Objects.FloatPropertyData,*') {
						$old = $value.Value
						$value.Value = [double] $key.Value
						$value.IsZero = $key.Value -eq 0
					} elseif ($value.StructType -eq 'Vector2D') {
						$range = @($key.Value)
						if ($range.Count -ne 2) { Write-Error "$($field.Name).$($key.Name) in loot.json is not a [min, max] pair." }
						$vector = $value.Value[0]
						$old = "[$($vector.Value.X), $($vector.Value.Y)]"
						$vector.Value.X = [double] $range[0]
						$vector.Value.Y = [double] $range[1]
						$vector.IsZero = $range[0] -eq 0 -and $range[1] -eq 0
					} else {
						Write-Error "$asset's $($field.Name) values are neither floats nor Vector2D."
					}
					Write-Host "  ${name}: $($field.Name)[$($key.Name)] $old -> $($key.Value | ConvertTo-Json -Compress)"
				}
			}
			default { Write-Error "$asset's $($field.Name) is not an int, bool or map." }
		}
	}

	Save-Asset $data (Join-Path $StageDir "$(Get-AssetPath $asset).uasset") -Parse
}

# ---------------------------------------------------------------- materials
# A material instance overrides a parent parameter with a ScalarParameterValues entry, matched by the name in its ParameterInfo.
# Only existing overrides are set. A new one would need a full ParameterInfo and its names added to the name map.
$materials = Read-EditList 'materials'
$entries = @($materials.PSObject.Properties)
$assets = @(Read-Assets $entries.Name -Parse)
for ($n = 0; $n -lt $entries.Count; $n++) {
	$entry = $entries[$n]
	$asset = $entry.Name
	$name = ($asset -split '/')[-1]
	if ($retarget.PSObject.Properties[$asset] -or $stats.PSObject.Properties[$asset] -or $supported.PSObject.Properties[$asset] -or $loadouts.PSObject.Properties[$asset] -or $loot.PSObject.Properties[$asset]) { Write-Error "$asset is listed in materials.json and another stage." }

	$data = $assets[$n]
	$instance = @($data.Exports | Where-Object ObjectName -eq $name)
	if ($instance.Count -ne 1) { Write-Error "$asset has no material instance export." }
	$scalars = @($instance[0].Data | Where-Object Name -eq 'ScalarParameterValues')
	if ($scalars.Count -ne 1) { Write-Error "$asset has no ScalarParameterValues." }

	foreach ($parameter in $entry.Value.PSObject.Properties) {
		$found = @($scalars[0].Value | Where-Object { (($_.Value | Where-Object Name -eq 'ParameterInfo').Value | Where-Object Name -eq 'Name').Value -eq $parameter.Name })
		if ($found.Count -ne 1) { Write-Error "$asset doesn't override $($parameter.Name)." }
		$value = $found[0].Value | Where-Object Name -eq 'ParameterValue'

		$old = $value.Value
		$value.Value = [double] $parameter.Value
		# An unversioned property flagged zero is left out of the export, as the game's own zero overrides are.
		$value.IsZero = $parameter.Value -eq 0
		Write-Host "  ${name}: $($parameter.Name) $old -> $($parameter.Value)"
	}

	Save-Asset $data (Join-Path $StageDir "$(Get-AssetPath $asset).uasset") -Parse
}

# ---------------------------------------------------------------- lights
# A flashlight or IR illuminator Blueprint has a SpotLight, whose light profile shapes the beam, and a flashlight component, which holds a white and an infrared intensity.
# Each listed one gets a profile of its own with a flood and an optional hot spot. Angles are half angles in degrees, brightness is in candela and range in metres.
# The profile and the cone multiply, so the cone is kept just outside the flood and only the profile shapes the beam.
$lights = Read-EditList 'lights'
$entries = @($lights.PSObject.Properties)
foreach ($entry in $entries) {
	$beam = $entry.Value
	foreach ($list in 'clone', 'retarget', 'stats', 'supported', 'containers', 'loadouts', 'loot', 'materials', 'defaults') {
		if ((Read-EditList $list).PSObject.Properties[$entry.Name]) { Write-Error "$($entry.Name) is listed in lights.json and $list.json." }
	}
	# A misspelled hotspot would otherwise read as a light without one.
	$unknown = @($beam.PSObject.Properties.Name | Where-Object { $_ -notin 'hotspot', 'flood', 'range' })
	if ($unknown.Count) { Write-Error "$($entry.Name) in lights.json has unknown keys: $($unknown -join ', '). Expected hotspot, flood and range." }
	foreach ($value in @($beam.flood.angle, $beam.flood.candela, $beam.range) + @(if ($beam.hotspot) { $beam.hotspot.angle, $beam.hotspot.candela })) {
		if (-not ($value -gt 0)) { Write-Error "$($entry.Name) in lights.json needs a flood and a range, and an angle and candela for the flood and for the hotspot if it has one, all above 0." }
	}
	if ($beam.hotspot -and ($beam.hotspot.angle -ge $beam.flood.angle -or $beam.hotspot.candela -le $beam.flood.candela)) { Write-Error "$($entry.Name) in lights.json has a hot spot wider or dimmer than its flood." }
	if ($beam.flood.angle -gt 80) { Write-Error "$($entry.Name) in lights.json has a flood wider than 80 degrees, more than a spot light's cone can hold." }
}
$profileSource = '/Game/Environment/Tools/LightProfilePack/Lighting/Profiles/LEDBeam1'
# Kept as JSON, so each entry edits its own copy.
$profileTemplate = if ($entries.Count) { @(Read-Assets $profileSource -Parse)[0] | ConvertTo-Json -Depth 100 }
$assets = @(Read-Assets $entries.Name -Parse)

function Get-LightProperty {
	param($Properties, [string] $Name, [string] $Asset)
	$found = @($Properties | Where-Object Name -eq $Name)
	if ($found.Count -ne 1) { Write-Error "$Asset has no $Name on its light." }
	$found[0]
}

for ($n = 0; $n -lt $entries.Count; $n++) {
	$asset = $entries[$n].Name
	$name = ($asset -split '/')[-1]
	$beam = $entries[$n].Value
	$data = $assets[$n]
	$spot = @($data.Exports | Where-Object ObjectName -eq 'SpotLight_GEN_VARIABLE')
	$component = @($data.Exports | Where-Object ObjectName -eq 'BP_FlashlightComponent_GEN_VARIABLE')
	if ($spot.Count -ne 1 -or $component.Count -ne 1) { Write-Error "$asset has no SpotLight with a flashlight component." }

	# A profile is 256 samples over 0 to 180 degrees, relative to the peak. The hot spot's angle is where it falls to half. The flood is even up to 70% of its angle and fades out by it.
	$step = 180 / 255
	$flux = 0.0
	$peak = if ($beam.hotspot) { $beam.hotspot.candela } else { $beam.flood.candela }
	$curve = foreach ($i in 0..255) {
		$angle = $i * $step
		$core = if ($beam.hotspot) { [math]::Exp(-[math]::Log(2) * [math]::Pow($angle / $beam.hotspot.angle, 4)) } else { 0.0 }
		# Double bounds, since 0 and 1 make PowerShell pick an integer overload that rounds the fade away.
		$fade = [math]::Clamp(($beam.flood.angle - $angle) / (0.3 * $beam.flood.angle), 0.0, 1.0)
		$flood = $beam.flood.candela / $peak * $fade * $fade * (3 - 2 * $fade)
		$sample = $flood + (1 - $flood) * $core
		$flux += $sample * [math]::Sin($angle * [math]::PI / 180) * $step * [math]::PI / 180 * 2 * [math]::PI
		$sample
	}
	$outer = $beam.flood.angle + 3
	# The engine spreads lumens evenly over the cone and scales them by the profile's TextureMultiplier. This pair gives the peak candela asked for, with the intensity equal to the lumens the beam really holds.
	$lumens = $peak * $flux
	$multiplier = 2 * [math]::PI * (1 - [math]::Cos($outer * [math]::PI / 180)) / $flux

	$profileName = "IES_$($name -replace '^BP_', '')"
	$profilePackage = "/Game/Mods/$modName/$profileName"
	$names = Get-AssetNames $profileSource $profilePackage
	$lightProfile = $profileTemplate | ConvertFrom-Json
	$lightProfile.NameMap = @($lightProfile.NameMap | ForEach-Object { $new = $names[$_]; if ($new) { $new } else { $_ } })
	$lightProfile.FolderName = $profilePackage
	$texture = $lightProfile.Exports[0]
	$texture.ObjectName = $profileName
	(Get-LightProperty $texture.Data 'TextureMultiplier' $profileSource).Value = $multiplier
	# The pixels, 256 RGBA half floats, follow the pixel format's name and 12 bytes of mip header. All four channels hold the sample.
	$bytes = [Convert]::FromBase64String($texture.Extras)
	$format = "PF_FloatRGBA`0"
	$pixels = [System.Text.Encoding]::Latin1.GetString($bytes).IndexOf($format, [StringComparison]::Ordinal) + $format.Length + 12
	if ($pixels -lt $format.Length + 12 -or $bytes.Length -lt $pixels + 2048 -or [BitConverter]::ToHalf($bytes, $pixels) -ne 1) { Write-Error "$profileSource doesn't hold its pixels where expected." }
	for ($i = 0; $i -lt 256; $i++) {
		$half = [BitConverter]::GetBytes([Half] $curve[$i])
		for ($channel = 0; $channel -lt 4; $channel++) { $half.CopyTo($bytes, $pixels + $i * 8 + $channel * 2) }
	}
	$texture.Extras = [Convert]::ToBase64String($bytes)
	Save-Asset $lightProfile (Join-Path $StageDir "$(Get-AssetPath $profilePackage).uasset") -Parse
	# Set-Retarget looks a target up in the game's paks unless it is listed here.
	$cloned.Add($profilePackage) | Out-Null

	$light = $spot[0]
	$import = $data.Imports[-1 - (Get-LightProperty $light.Data 'IESTexture' $asset).Value]
	Set-Retarget $data $asset ([pscustomobject]@{ $data.Imports[-1 - $import.OuterIndex].ObjectName = $profilePackage })
	$settings = Get-LightProperty $component[0].Data 'LightSettings' $asset
	(Get-LightProperty $light.Data 'InnerConeAngle' $asset).Value = [double] $beam.flood.angle
	(Get-LightProperty $light.Data 'OuterConeAngle' $asset).Value = [double] $outer
	(Get-LightProperty $light.Data 'AttenuationRadius' $asset).Value = [double] $beam.range * 100
	# The component's value is the one meant for the lit light. The light's own is kept in step with it.
	(Get-LightProperty $light.Data 'Intensity' $asset).Value = $lumens
	# Only the IR illuminators set bHasInfraredMode. Their white intensity is zero and has to stay so, or they would light up without night vision.
	$infrared = @($component[0].Data | Where-Object Name -eq 'bHasInfraredMode')
	$intensityName = if ($infrared.Count -and $infrared[0].Value) { 'LightIntensitiesInfrared' } else { 'LightIntensities' }
	(Get-LightProperty $settings.Value $intensityName $asset).Value = $lumens
	# The light function dims the beam by its place in the cone, on top of the profile.
	$light.Data = @($light.Data | Where-Object Name -ne 'LightFunctionMaterial')

	Save-Asset $data (Join-Path $StageDir "$(Get-AssetPath $asset).uasset") -Parse
	$hotspot = if ($beam.hotspot) { "hot spot $($beam.hotspot.angle) deg $($beam.hotspot.candela) cd, " }
	Write-Host ("  {0}: {1}flood {2} deg {3} cd, {4} m, {5:n0} lm" -f $name, $hotspot, $beam.flood.angle, $beam.flood.candela, $beam.range, $lumens)
}
# ---------------------------------------------------------------- defaults
# A Blueprint's class default object holds the values its instances spawn with, e.g. a grenade's damage. A listed value is set there.
# A key is a dotted path. A first segment naming a default subobject moves to it, e.g. ProjectileMovement.MinFrictionFraction on a grenade's movement component.
# The next segment is a property. Further segments walk struct members by name and arrays by index down to a float or a field of a native struct, e.g. LifetimeScaleCurve.EditorCurveData.Keys.1.Time.
# A property the target doesn't set is inherited, so it is copied in from the same target in the nearest Blueprint parent that sets it, which also confirms its name and type.
# A float no Blueprint parent sets has only a native default, so it is created. The usmap is then all that vouches for it: UAssetGUI writes unversioned properties by its schema and fails on a name it lacks.
$defaults = Read-EditList 'defaults'
$entries = @($defaults.PSObject.Properties)
$assets = @(Read-Assets $entries.Name -Parse)

# The export holding a listed property: the class default object, or its default subobject named by the key's prefix.
function Find-DefaultsTarget {
	param($Data, [string] $Cdo, [string] $Subobject)
	$exports = @($Data.Exports)
	$index = [array]::IndexOf($exports, @($exports | Where-Object ObjectName -eq $Cdo)[0]) + 1
	if (-not $index) { return $null }
	if (-not $Subobject) { return $exports[$index - 1] }
	@($exports | Where-Object { $_.ObjectName -eq $Subobject -and $_.OuterIndex -eq $index })[0]
}

# The object and member a path below a property ends at: a float property's Value, or a field of a native struct such as a curve key.
function Resolve-DefaultsPath {
	param($Property, [string[]] $Segments, [string] $Key)
	$node = $Property
	for ($i = 0; $i -lt $Segments.Count; $i++) {
		$segment = $Segments[$i]
		if ($node.'$type' -like 'UAssetAPI.PropertyTypes.Objects.ArrayPropertyData,*') {
			$items = @($node.Value)
			if ($segment -notmatch '^\d+$' -or [int] $segment -ge $items.Count) { Write-Error "$Key`: no item $segment in $($node.Name)." }
			$node = $items[[int] $segment]
			continue
		}
		$value = $node.Value
		if ($value -is [array]) {
			$child = @($value | Where-Object Name -eq $segment)[0]
			if ($child) {
				$node = $child
				continue
			}
			# A native struct such as a curve key is one typed entry holding its fields as an object.
			if ($value.Count -eq 1 -and $value[0].Value -is [pscustomobject]) { $value = $value[0].Value }
		}
		if ($value -is [pscustomobject] -and $value.PSObject.Properties[$segment] -and $i -eq $Segments.Count - 1) { return @{ Holder = $value; Member = $segment } }
		Write-Error "$Key`: no $segment in $($node.Name)."
	}
	if ($node.'$type' -notlike 'UAssetAPI.PropertyTypes.Objects.FloatPropertyData,*') { Write-Error "$Key is not a float." }
	@{ Holder = $node; Member = 'Value'; Float = $true }
}

for ($n = 0; $n -lt $entries.Count; $n++) {
	$entry = $entries[$n]
	$asset = $entry.Name
	$name = ($asset -split '/')[-1]
	if ($retarget.PSObject.Properties[$asset] -or $stats.PSObject.Properties[$asset] -or $supported.PSObject.Properties[$asset] -or $loadouts.PSObject.Properties[$asset] -or $loot.PSObject.Properties[$asset] -or $materials.PSObject.Properties[$asset]) { Write-Error "$asset is listed in defaults.json and another stage." }

	$data = $assets[$n]
	$cdo = @($data.Exports | Where-Object ObjectName -eq "Default__${name}_C")
	if ($cdo.Count -ne 1) { Write-Error "$asset has no class default object." }

	foreach ($field in $entry.Value.PSObject.Properties) {
		$segments = @($field.Name -split '\.')
		$subobject = ''
		$object = Find-DefaultsTarget $data "Default__${name}_C" $segments[0]
		if ($object -and $segments.Count -gt 1) {
			$subobject = $segments[0]
			$segments = @($segments | Select-Object -Skip 1)
		} else {
			$object = $cdo[0]
		}
		$propertyName = $segments[0]
		$path = @($segments | Select-Object -Skip 1)

		$property = @($object.Data | Where-Object Name -eq $propertyName)
		$native = $false
		if (-not $property.Count) {
			$source = $data
			$class = $data.Exports[$cdo[0].ClassIndex - 1]
			while (-not $property.Count) {
				$parent = $source.Imports[-1 - $class.SuperStruct]
				$package = $source.Imports[-1 - $parent.OuterIndex].ObjectName
				if (-not $package.StartsWith('/Game/')) { break }
				$source = @(Read-Assets $package -Parse)[0]
				$parentTarget = Find-DefaultsTarget $source "Default__$($parent.ObjectName)" $subobject
				$property = @(if ($parentTarget) { @($parentTarget.Data) | Where-Object Name -eq $propertyName })
				$class = @($source.Exports | Where-Object ObjectName -eq $parent.ObjectName)[0]
			}
			$native = -not $property.Count
			if ($native -and $path.Count) { Write-Error "$asset`: no Blueprint parent sets $propertyName, and only a float property can be created." }
			$property = @(if ($native) {
				# Unversioned property names come from the usmap schema, not the name map, so the new name needs no name map entry.
				[pscustomobject]@{ '$type' = 'UAssetAPI.PropertyTypes.Objects.FloatPropertyData, UAssetAPI'; Name = $propertyName; ArrayIndex = 0; PropertyGuid = $null; IsZero = $false; PropertyTagFlags = 'None'; PropertyTypeName = $null; PropertyTagExtensions = 'NoExtension'; Value = 0.0 }
			} else {
				$property[0] | ConvertTo-Json -Depth 100 | ConvertFrom-Json
			})
			# UAssetAPI writes unversioned properties in schema order, so appending is safe.
			$object.Data = @($object.Data) + $property
		}

		$target = Resolve-DefaultsPath $property[0] $path "$asset $($field.Name)"
		$old = if ($native) { 'native default' } else { $target.Holder.($target.Member) }
		$target.Holder.($target.Member) = [double] $field.Value
		# An unversioned property flagged zero is left out of the export.
		if ($target.Float) { $target.Holder.IsZero = $field.Value -eq 0 }
		Write-Host "  ${name}: $($field.Name) $old -> $($field.Value)"
	}

	Save-Asset $data (Join-Path $StageDir "$(Get-AssetPath $asset).uasset") -Parse
}

Save-QueuedAssets

# ---------------------------------------------------------------- pack
function New-Pak {
	param([string] $Path, [string] $From)
	New-Item -ItemType Directory -Force (Split-Path $Path) | Out-Null
	# repak writes each entry's data as its thread finishes, so with more than one rayon thread the same stage packs to different bytes. Restored after, so the limit reaches no other tool.
	$threads = $env:RAYON_NUM_THREADS
	$env:RAYON_NUM_THREADS = 1
	try { & $Repak pack -q --version $pakVersion --mount-point '../../../' $From $Path } finally { $env:RAYON_NUM_THREADS = $threads }
	if ($LASTEXITCODE) { Write-Error "repak failed to pack $Path from $From." }
}

$distDir = Join-Path $root 'dist'
$pakPath = Join-Path $distDir $PakName
New-Pak $pakPath $StageDir

# Packed from a copy, so the stage left for inspection is the standard pak's.
if ($standardOnly.Count) {
	$coopPath = Join-Path $distDir "coop\$PakName"
	$coopStage = Join-Path $work 'coop'
	Copy-Item $StageDir $coopStage -Recurse
	Remove-Item @($standardOnly | ForEach-Object { Join-Path $coopStage ([System.IO.Path]::GetRelativePath($StageDir, $_)) })
	New-Pak $coopPath $coopStage
	Write-Host "  coop pak -> $coopPath"
	if ($Coop) { $pakPath = $coopPath }
}
Remove-Item $work -Recurse -Force

$pakDest = New-Item -ItemType Directory -Force (Join-Path $PaksDir '~mods')
Copy-Item $pakPath $pakDest -Force
Join-Path $pakDest $PakName
