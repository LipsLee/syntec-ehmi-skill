[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$DiskCPath,

    [string[]]$ProbeRelativePath = @(),

    [string]$ProcessName = 'CncMon32',

    [switch]$IncludeHashes,

    [switch]$AsJson,

    [string]$OutputJson
)

$ErrorActionPreference = 'Stop'

function Resolve-EhmiDiskC {
    param([string]$Path)

    $full = [IO.Path]::GetFullPath($Path).TrimEnd([char]'\', [char]'/')
    if (-not (Test-Path -LiteralPath $full -PathType Container)) {
        throw "Path does not exist or is not a directory: $Path"
    }

    if ([IO.Path]::GetFileName($full) -ieq 'DiskC') {
        return (Resolve-Path -LiteralPath $full).ProviderPath.TrimEnd([char]'\')
    }

    $child = Join-Path $full 'DiskC'
    if (Test-Path -LiteralPath $child -PathType Container) {
        return (Resolve-Path -LiteralPath $child).ProviderPath.TrimEnd([char]'\')
    }

    throw "DiskC workspace not found. Pass either the DiskC directory or its parent: $Path"
}

function New-FileRecord {
    param(
        [Parameter(Mandatory = $true)]
        [System.IO.FileInfo]$File,

        [switch]$WithHash
    )

    $hash = $null
    if ($WithHash) {
        $hash = (Get-FileHash -LiteralPath $File.FullName -Algorithm SHA256).Hash
    }

    [pscustomobject]@{
        path     = $File.FullName
        length   = $File.Length
        modified = $File.LastWriteTime.ToString('o')
        sha256   = $hash
    }
}

function Get-FilesByFilter {
    param(
        [string]$Root,
        [string]$Filter
    )

    if ([string]::IsNullOrWhiteSpace($Root) -or -not (Test-Path -LiteralPath $Root -PathType Container)) {
        return @()
    }

    @(Get-ChildItem -LiteralPath $Root -Recurse -File -Filter $Filter -ErrorAction SilentlyContinue)
}

function Get-TemplateVersion {
    param([string]$ConfigPath)

    if ([string]::IsNullOrWhiteSpace($ConfigPath) -or -not (Test-Path -LiteralPath $ConfigPath -PathType Leaf)) {
        return $null
    }

    $section = ''
    foreach ($line in Get-Content -LiteralPath $ConfigPath -ErrorAction SilentlyContinue) {
        if ($line -match '^\s*\[([^\]]+)\]\s*$') {
            $section = $Matches[1].Trim()
            continue
        }
        if ($section -ieq 'Template' -and $line -match '^\s*Version\s*=\s*(.+?)\s*$') {
            return $Matches[1].Trim()
        }
    }

    return $null
}

function Test-PathInsideRoot {
    param(
        [string]$Path,
        [string]$Root
    )

    if ([string]::IsNullOrWhiteSpace($Path)) {
        return $false
    }

    if ($Path.Equals($Root, [StringComparison]::OrdinalIgnoreCase)) {
        return $true
    }

    $prefix = $Root.TrimEnd([char]'\') + '\'
    return $Path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)
}

$diskC = Resolve-EhmiDiskC -Path $DiskCPath
$projectRoot = Split-Path -Parent $diskC

$paths = [ordered]@{
    diskC             = $diskC
    projectRoot       = $projectRoot
    configIni         = Join-Path $diskC 'Config.ini'
    customPrimary     = Join-Path $diskC 'OpenCnc Shared\OCRes'
    standardPrimary   = Join-Path $diskC 'OpenCnc Shared\StdMMIRes'
    customLegacy      = Join-Path $diskC 'OCRes'
    standardLegacy    = Join-Path $diskC 'StdMMIRes'
    screenPrimary     = Join-Path $diskC 'OpenCnc Shared\OCRes\Screen'
    screenLegacy      = Join-Path $diskC 'OCRes\Screen'
    appDataPrimary    = Join-Path $diskC 'OpenCnc Shared\OCRes\Common\AppData'
    appDataLegacy     = Join-Path $diskC 'OCRes\Common\AppData'
    openCncBin        = Join-Path $diskC 'OpenCNC\Bin'
    defaultCncMonExe  = Join-Path $diskC 'OpenCNC\Bin\CncMon32.exe'
}

$existingCustomRoots = @()
foreach ($candidate in @($paths.customPrimary, $paths.customLegacy)) {
    if (Test-Path -LiteralPath $candidate -PathType Container) {
        $existingCustomRoots += (Resolve-Path -LiteralPath $candidate).ProviderPath
    }
}

$existingStandardRoots = @()
foreach ($candidate in @($paths.standardPrimary, $paths.standardLegacy)) {
    if (Test-Path -LiteralPath $candidate -PathType Container) {
        $existingStandardRoots += (Resolve-Path -LiteralPath $candidate).ProviderPath
    }
}

$screenRoots = @()
foreach ($candidate in @($paths.screenPrimary, $paths.screenLegacy)) {
    if (Test-Path -LiteralPath $candidate -PathType Container) {
        $screenRoots += (Resolve-Path -LiteralPath $candidate).ProviderPath
    }
}

$appDataRoots = @()
foreach ($root in $existingCustomRoots) {
    $appData = Join-Path $root 'Common\AppData'
    if (Test-Path -LiteralPath $appData -PathType Container) {
        $appDataRoots += (Resolve-Path -LiteralPath $appData).ProviderPath
    }
}
$appDataRoots = @($appDataRoots | Sort-Object -Unique)
$screenRoots = @(@($screenRoots + $appDataRoots) | Sort-Object -Unique)

$configVersion = Get-TemplateVersion -ConfigPath $paths.configIni
$binaryVersion = $null
if (Test-Path -LiteralPath $paths.defaultCncMonExe -PathType Leaf) {
    $binaryVersion = (Get-Item -LiteralPath $paths.defaultCncMonExe).VersionInfo.FileVersion
}

$cncVersion = $configVersion
$versionSource = 'Config.ini'
if ([string]::IsNullOrWhiteSpace($cncVersion)) {
    $cncVersion = $binaryVersion
    $versionSource = 'CncMon32.exe'
}

$screenXmlFiles = @()
foreach ($root in $screenRoots) {
    $screenXmlFiles += @(Get-ChildItem -LiteralPath $root -Recurse -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Extension -ieq '.xml' -or $_.Extension -ieq '.scr' })
}

$screenTemplateDirs = @($screenXmlFiles |
    Where-Object { $_.Extension -ieq '.scr' } |
    ForEach-Object { $_.DirectoryName } |
    Sort-Object -Unique)
$screenTemplateBrowsers = @($screenXmlFiles |
    Where-Object {
        $_.Extension -ieq '.xml' -and
        $_.Name -match '^Scr_' -and
        $_.DirectoryName -match '\\OCRes\\Screen\\'
    })

$fenuFiles = @()
$customFenuKinds = @(
    @{ Relative = 'Common\CustomFenu\ModifyFenu'; Kind = 'modify-fenu' },
    @{ Relative = 'Common\CustomFenu\AttachFenu'; Kind = 'attach-fenu' }
)
foreach ($root in $existingCustomRoots) {
    foreach ($spec in $customFenuKinds) {
        $dir = Join-Path $root $spec.Relative
        if (-not (Test-Path -LiteralPath $dir -PathType Container)) {
            continue
        }
        foreach ($file in @(Get-ChildItem -LiteralPath $dir -File -Filter '*.xml' -ErrorAction SilentlyContinue)) {
            $hash = $null
            if ($IncludeHashes) {
                $hash = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
            }
            $fenuFiles += [pscustomobject]@{
                path     = $file.FullName
                length   = $file.Length
                modified = $file.LastWriteTime.ToString('o')
                sha256   = $hash
                layer    = 'custom'
                kind     = $spec.Kind
            }
        }
    }

    foreach ($legacyName in @('CusCncFenu.xml', 'CusCncFenu5.xml')) {
        $legacy = Join-Path $root "Common\$legacyName"
        if (-not (Test-Path -LiteralPath $legacy -PathType Leaf)) {
            continue
        }
        $item = Get-Item -LiteralPath $legacy
        $hash = $null
        if ($IncludeHashes) {
            $hash = (Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash
        }
        $fenuFiles += [pscustomobject]@{
            path     = $item.FullName
            length   = $item.Length
            modified = $item.LastWriteTime.ToString('o')
            sha256   = $hash
            layer    = 'custom'
            kind     = 'legacy-fenu'
        }
    }
}

foreach ($root in $existingStandardRoots) {
    $common = Join-Path $root 'Common'
    if (-not (Test-Path -LiteralPath $common -PathType Container)) {
        continue
    }
    foreach ($file in @(Get-ChildItem -LiteralPath $common -File -Filter 'CncFenu*.xml' -ErrorAction SilentlyContinue)) {
        $hash = $null
        if ($IncludeHashes) {
            $hash = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
        }
        $fenuFiles += [pscustomobject]@{
            path     = $file.FullName
            length   = $file.Length
            modified = $file.LastWriteTime.ToString('o')
            sha256   = $hash
            layer    = 'standard'
            kind     = 'standard-fenu'
        }
    }
}
$fenuFiles = @($fenuFiles | Sort-Object -Property path -Unique)

$configCandidates = @()
$configSpecs = @(
    @{ Relative = 'Common\AppData\Backgnd.xml'; Kind = 'background' },
    @{ Relative = 'Common\MMIConfig_Customer.xml'; Kind = 'mmi-config' },
    @{ Relative = 'Common\MMIConfig.xml'; Kind = 'mmi-config' },
    @{ Relative = 'Common\AppData\SyntecKeyBoard.xml'; Kind = 'custom-keyboard' },
    @{ Relative = 'Common\SyntecParam.xml'; Kind = 'parameter-group' },
    @{ Relative = 'Common\KeywordSetting.xml'; Kind = 'keyword-setting' },
    @{ Relative = 'Common\ParamExt.pxt'; Kind = 'extended-parameter' },
    @{ Relative = 'Common\PARAMEXT.PXT'; Kind = 'extended-parameter' },
    @{ Relative = 'Common\Image\SB_logo.bmp'; Kind = 'boot-logo-2' },
    @{ Relative = 'Common\Image\Bootcepc.bmp'; Kind = 'boot-logo-1' }
)
foreach ($root in $existingCustomRoots) {
    foreach ($spec in $configSpecs) {
        $candidate = Join-Path $root $spec.Relative
        if (-not (Test-Path -LiteralPath $candidate -PathType Leaf)) {
            continue
        }
        $item = Get-Item -LiteralPath $candidate
        $hash = $null
        if ($IncludeHashes) {
            $hash = (Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash
        }
        $configCandidates += [pscustomobject]@{
            path     = $item.FullName
            length   = $item.Length
            modified = $item.LastWriteTime.ToString('o')
            sha256   = $hash
            layer    = 'custom'
            kind     = $spec.Kind
        }
    }

    $schemaDir = Join-Path $root 'Common\Schema'
    if (Test-Path -LiteralPath $schemaDir -PathType Container) {
        foreach ($file in @(Get-ChildItem -LiteralPath $schemaDir -File -Filter '*.xml' -ErrorAction SilentlyContinue)) {
            $hash = $null
            if ($IncludeHashes) {
                $hash = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
            }
            $configCandidates += [pscustomobject]@{
                path     = $file.FullName
                length   = $file.Length
                modified = $file.LastWriteTime.ToString('o')
                sha256   = $hash
                layer    = 'custom'
                kind     = 'xml-schema'
            }
        }
    }

    foreach ($file in @(Get-ChildItem -LiteralPath $root -Recurse -File -Filter 'ParamExt_*.xml' -ErrorAction SilentlyContinue)) {
        $hash = $null
        if ($IncludeHashes) {
            $hash = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
        }
        $configCandidates += [pscustomobject]@{
            path     = $file.FullName
            length   = $file.Length
            modified = $file.LastWriteTime.ToString('o')
            sha256   = $hash
            layer    = 'custom'
            kind     = 'param-string'
        }
    }
}

$mmiSetting = Join-Path $diskC 'MakerData\KeyBoard\MMISetting.xml'
if (Test-Path -LiteralPath $mmiSetting -PathType Leaf) {
    $item = Get-Item -LiteralPath $mmiSetting
    $hash = $null
    if ($IncludeHashes) {
        $hash = (Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash
    }
    $configCandidates += [pscustomobject]@{
        path     = $item.FullName
        length   = $item.Length
        modified = $item.LastWriteTime.ToString('o')
        sha256   = $hash
        layer    = 'controller'
        kind     = 'keyboard-setting'
    }
}
$configCandidates = @($configCandidates | Sort-Object -Property path -Unique)

$monitorFiles = @()
$monitorSearchRoots = @($paths.openCncBin,
    (Join-Path $diskC 'OpenCnc Shared\StdMMIRes\Module'),
    (Join-Path $diskC 'OpenCnc Shared\OCRes\Module'))
foreach ($root in $monitorSearchRoots) {
    $monitorFiles += @(Get-FilesByFilter -Root $root -Filter 'Monitor32*.dll')
}

$stringRoots = @()
foreach ($root in $existingCustomRoots) {
    $stringRoots += @(Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue |
        ForEach-Object {
            $stringDir = Join-Path $_.FullName 'String'
            if (Test-Path -LiteralPath $stringDir -PathType Container) {
                $stringDir
            }
        })
    $commonString = Join-Path $root 'Common\String'
    if (Test-Path -LiteralPath $commonString -PathType Container) {
        $stringRoots += $commonString
    }
}
$stringRoots = @($stringRoots | Sort-Object -Unique)

$zeroByteScreens = @($screenXmlFiles | Where-Object { $_.Length -eq 0 })

$probes = @()
foreach ($relative in $ProbeRelativePath) {
    if ([string]::IsNullOrWhiteSpace($relative)) {
        continue
    }

    $candidates = @()
    foreach ($root in @($existingCustomRoots + $existingStandardRoots)) {
        $candidate = Join-Path $root $relative
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            $item = Get-Item -LiteralPath $candidate
            $hash = (Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash
            $candidates += [pscustomobject]@{
                root     = $root
                path     = $item.FullName
                length   = $item.Length
                modified = $item.LastWriteTime.ToString('o')
                sha256   = $hash
            }
        }
    }

    $probes += [pscustomobject]@{
        relativePath = $relative
        count        = $candidates.Count
        distinctHash = @($candidates | Select-Object -ExpandProperty sha256 -Unique).Count
        candidates   = $candidates
    }
}

$warnings = @()
if ($existingCustomRoots.Count -eq 0) {
    $warnings += 'No custom OCRes layer found.'
}
if ($existingCustomRoots.Count -gt 1) {
    $warnings += 'Both primary and legacy custom roots exist; confirm the loaded copy before editing.'
}
if ($appDataRoots.Count -gt 0 -and @($screenRoots | Where-Object { $_ -match '\\Screen$' }).Count -gt 0) {
    $warnings += 'Both Screen and Common\AppData screen roots exist; confirm which model the current project loads (Shift+F12).'
}
if (@($fenuFiles | Where-Object { $_.kind -eq 'modify-fenu' }).Count -gt 0 -and
    @($fenuFiles | Where-Object { $_.kind -eq 'attach-fenu' }).Count -gt 0) {
    $warnings += 'Both ModifyFenu and AttachFenu files exist; verify Fenu name/priority before editing.'
}
if ($zeroByteScreens.Count -gt 0) {
    $warnings += "Found $($zeroByteScreens.Count) zero-byte screen XML/SCR file(s); inspect before editing."
}
if ($diskC -match '[^\u0000-\u007F]') {
    $warnings += 'DiskC path contains non-ASCII characters; legacy Syntec tools may be path-sensitive.'
}
if ($diskC.Length -gt 100) {
    $warnings += "DiskC path is $($diskC.Length) characters; prefer short English paths for long-term use."
}
foreach ($probe in $probes) {
    if ($probe.count -eq 0) {
        $warnings += "Probe not found: $($probe.relativePath)"
    }
    elseif ($probe.distinctHash -gt 1) {
        $warnings += "Probe has diverging copies: $($probe.relativePath)"
    }
}

$processInfo = $null
$processBaseName = [IO.Path]::GetFileNameWithoutExtension($ProcessName)
$running = @(Get-Process -Name $processBaseName -ErrorAction SilentlyContinue)
if ($running.Count -gt 0) {
    $first = $running | Select-Object -First 1
    $processPath = $null
    try {
        $processPath = $first.Path
    }
    catch {
        $processPath = $null
    }
    $processInfo = [pscustomobject]@{
        name         = $first.ProcessName
        id           = $first.Id
        path         = $processPath
        startTime    = $first.StartTime.ToString('o')
        windowTitle  = $first.MainWindowTitle
        count        = $running.Count
    }
    if (-not [string]::IsNullOrWhiteSpace($processPath) -and
        -not (Test-PathInsideRoot -Path $processPath -Root $diskC)) {
        $warnings += "Running $processBaseName is outside the requested DiskC: $processPath"
    }
}

$result = [pscustomobject]@{
    schema             = 'syntec-ehmi-workspace/v1'
    generatedAt        = (Get-Date).ToString('o')
    diskC              = $diskC
    projectRoot        = $projectRoot
    cncVersion         = $cncVersion
    versionSource      = $versionSource
    configVersion      = $configVersion
    binaryVersion      = $binaryVersion
    paths              = [pscustomobject]$paths
    customRoots        = $existingCustomRoots
    standardRoots      = $existingStandardRoots
    screenRoots        = $screenRoots
    appDataRoots       = $appDataRoots
    stringRoots        = $stringRoots
    screenModels       = [pscustomobject]@{
        screenTemplateDirCount      = $screenTemplateDirs.Count
        screenTemplateBrowserCount  = $screenTemplateBrowsers.Count
        screenTemplateDirs          = @($screenTemplateDirs)
        customXmlRoots              = @($appDataRoots)
    }
    counts             = [pscustomobject]@{
        screenXmlScr   = $screenXmlFiles.Count
        screenTemplates = $screenTemplateDirs.Count
        screenTemplateBrowsers = $screenTemplateBrowsers.Count
        zeroByteScreens = $zeroByteScreens.Count
        fenuFiles      = $fenuFiles.Count
        configFiles    = $configCandidates.Count
        monitorDlls    = $monitorFiles.Count
    }
    fenuCandidates     = @($fenuFiles)
    configCandidates   = @($configCandidates)
    monitorCandidates  = @($monitorFiles | ForEach-Object { New-FileRecord -File $_ -WithHash:$IncludeHashes })
    zeroByteScreenFiles = @($zeroByteScreens | Select-Object -First 20 -ExpandProperty FullName)
    probes             = $probes
    process            = $processInfo
    warnings           = $warnings
}

$json = $result | ConvertTo-Json -Depth 10
if (-not [string]::IsNullOrWhiteSpace($OutputJson)) {
    $outputFull = [IO.Path]::GetFullPath($OutputJson)
    $outputDir = Split-Path -Parent $outputFull
    if (-not (Test-Path -LiteralPath $outputDir -PathType Container)) {
        New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
    }
    [IO.File]::WriteAllText($outputFull, $json, (New-Object System.Text.UTF8Encoding($false)))
}

if ($AsJson) {
    Write-Output $json
}
else {
    Write-Output $result
}

