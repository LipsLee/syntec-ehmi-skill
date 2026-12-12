[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$DiskCPath,

    [Parameter(Mandatory = $true)]
    [string[]]$RelativePath,

    [string]$BackupRoot,

    [string]$Label = 'ehmi-change',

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

function Test-PathInsideRoot {
    param(
        [string]$Path,
        [string]$Root
    )

    if ($Path.Equals($Root, [StringComparison]::OrdinalIgnoreCase)) {
        return $true
    }

    $prefix = $Root.TrimEnd([char]'\') + '\'
    return $Path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)
}

$diskC = Resolve-EhmiDiskC -Path $DiskCPath
$rootResolved = (Resolve-Path -LiteralPath $diskC).ProviderPath.TrimEnd([char]'\')

if ([string]::IsNullOrWhiteSpace($BackupRoot)) {
    $projectRoot = Split-Path -Parent $rootResolved
    $BackupRoot = Join-Path $projectRoot 'ehmi-backups'
}
$backupRootFull = [IO.Path]::GetFullPath($BackupRoot)

if (Test-PathInsideRoot -Path $backupRootFull -Root $rootResolved) {
    throw "BackupRoot must be outside DiskC so backups are not loaded as controller resources."
}

$resolvedFiles = @()
foreach ($relative in $RelativePath) {
    if ([string]::IsNullOrWhiteSpace($relative)) {
        continue
    }

    $candidate = $relative
    if (-not [IO.Path]::IsPathRooted($candidate)) {
        $candidate = Join-Path $rootResolved $relative
    }
    $candidateFull = [IO.Path]::GetFullPath($candidate)

    if (-not (Test-Path -LiteralPath $candidateFull -PathType Leaf)) {
        throw "Source file not found: $relative"
    }

    $resolved = (Resolve-Path -LiteralPath $candidateFull).ProviderPath
    if (-not (Test-PathInsideRoot -Path $resolved -Root $rootResolved)) {
        throw "Refusing to back up a file outside DiskC: $resolved"
    }

    $relativeOut = $resolved.Substring($rootResolved.Length).TrimStart([char]'\')
    $resolvedFiles += [pscustomobject]@{
        fullPath     = $resolved
        relativePath = $relativeOut
    }
}

if ($resolvedFiles.Count -eq 0) {
    throw 'No source files were provided.'
}

$duplicateTargets = @($resolvedFiles | Group-Object fullPath | Where-Object { $_.Count -gt 1 })
if ($duplicateTargets.Count -gt 0) {
    throw "Duplicate backup targets were provided: $($duplicateTargets.Name -join ', ')"
}

$safeLabel = $Label -replace '[^A-Za-z0-9._-]', '-'
if ([string]::IsNullOrWhiteSpace($safeLabel)) {
    $safeLabel = 'ehmi-change'
}

$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss_fff'
$backupDir = Join-Path $backupRootFull "$timestamp`_$safeLabel"
$filesDir = Join-Path $backupDir 'files'
New-Item -ItemType Directory -Path $filesDir -Force | Out-Null

$records = @()
foreach ($item in $resolvedFiles) {
    $source = Get-Item -LiteralPath $item.fullPath
    $sourceHash = (Get-FileHash -LiteralPath $source.FullName -Algorithm SHA256).Hash

    $destRelative = $item.relativePath
    $dest = Join-Path $filesDir $destRelative
    $destParent = Split-Path -Parent $dest
    if (-not (Test-Path -LiteralPath $destParent -PathType Container)) {
        New-Item -ItemType Directory -Path $destParent -Force | Out-Null
    }

    Copy-Item -LiteralPath $source.FullName -Destination $dest -Force
    $destHash = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash
    if ($sourceHash -ne $destHash) {
        throw "Backup hash mismatch: $($source.FullName)"
    }

    $records += [pscustomobject]@{
        originalPath = $source.FullName
        relativePath = $destRelative
        backupPath   = $dest
        length       = $source.Length
        modified     = $source.LastWriteTime.ToString('o')
        sha256       = $sourceHash
        backupSha256 = $destHash
    }
}

$manifest = [pscustomobject]@{
    schema      = 'syntec-ehmi-backup/v1'
    createdAt   = (Get-Date).ToString('o')
    diskC       = $rootResolved
    label       = $safeLabel
    backupDir   = $backupDir
    filesDir    = $filesDir
    fileCount   = $records.Count
    files       = $records
    restoreHint = 'Close CncMon32, copy each backupPath back to originalPath, verify SHA-256, then restart.'
}

$manifestPath = Join-Path $backupDir 'manifest.json'
$manifestJson = $manifest | ConvertTo-Json -Depth 8
[IO.File]::WriteAllText($manifestPath, $manifestJson, (New-Object System.Text.UTF8Encoding($false)))

$result = [pscustomobject]@{
    backupDir    = $backupDir
    manifestPath = $manifestPath
    fileCount    = $records.Count
    files        = $records
}

$resultJson = $result | ConvertTo-Json -Depth 8
if (-not [string]::IsNullOrWhiteSpace($OutputJson)) {
    $outputFull = [IO.Path]::GetFullPath($OutputJson)
    $outputDir = Split-Path -Parent $outputFull
    if (-not (Test-Path -LiteralPath $outputDir -PathType Container)) {
        New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
    }
    [IO.File]::WriteAllText($outputFull, $resultJson, (New-Object System.Text.UTF8Encoding($false)))
}

if ($AsJson) {
    Write-Output $resultJson
}
else {
    Write-Output $result
}

