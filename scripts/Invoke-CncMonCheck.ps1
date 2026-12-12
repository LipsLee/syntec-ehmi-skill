[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$DiskCPath,

    [string]$ProcessName = 'CncMon32',

    [string]$ExePath,

    [switch]$Restart,

    [string]$Keys,

    [string]$CapturePath,

    [int]$StartupWaitSeconds = 15,

    [int]$KeyDelayMs = 350,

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

    if ([string]::IsNullOrWhiteSpace($Path)) {
        return $false
    }

    if ($Path.Equals($Root, [StringComparison]::OrdinalIgnoreCase)) {
        return $true
    }

    $prefix = $Root.TrimEnd([char]'\') + '\'
    return $Path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)
}

try {
    Add-Type -AssemblyName System.Drawing
}
catch {
    Add-Type -AssemblyName System.Drawing.Common
}

if (-not ('SyntecEhmiNative' -as [type])) {
    Add-Type @'
using System;
using System.Runtime.InteropServices;

public static class SyntecEhmiNative
{
    [DllImport("user32.dll")]
    public static extern bool PostMessage(IntPtr hWnd, uint msg, IntPtr wParam, IntPtr lParam);

    [DllImport("user32.dll")]
    public static extern bool GetWindowRect(IntPtr hWnd, out RECT rect);

    [DllImport("user32.dll")]
    public static extern bool PrintWindow(IntPtr hWnd, IntPtr hdc, uint flags);

    [DllImport("user32.dll")]
    public static extern bool ShowWindow(IntPtr hWnd, int command);

    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT
    {
        public int Left;
        public int Top;
        public int Right;
        public int Bottom;
    }
}
'@
}

function Wait-MainWindow {
    param(
        [System.Diagnostics.Process]$Process,
        [int]$Seconds
    )

    $deadline = (Get-Date).AddSeconds($Seconds)
    do {
        Start-Sleep -Milliseconds 500
        $Process.Refresh()
        if ($Process.HasExited) {
            throw "Process exited before creating a main window: $($Process.ProcessName)"
        }
        if ($Process.MainWindowHandle -ne [IntPtr]::Zero) {
            return $Process.MainWindowHandle
        }
    }
    while ((Get-Date) -lt $deadline)

    throw "Timed out waiting for the main window: $($Process.ProcessName)"
}

function Save-WindowCapture {
    param(
        [IntPtr]$Handle,
        [string]$Path
    )

    $rect = New-Object SyntecEhmiNative+RECT
    if (-not [SyntecEhmiNative]::GetWindowRect($Handle, [ref]$rect)) {
        throw 'GetWindowRect failed.'
    }

    $width = $rect.Right - $rect.Left
    $height = $rect.Bottom - $rect.Top
    if ($width -le 0 -or $height -le 0) {
        throw "Invalid window size: ${width}x${height}"
    }

    $outputFull = [IO.Path]::GetFullPath($Path)
    $outputDir = Split-Path -Parent $outputFull
    if (-not (Test-Path -LiteralPath $outputDir -PathType Container)) {
        New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
    }

    $bitmap = New-Object System.Drawing.Bitmap $width, $height
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $hdc = $graphics.GetHdc()
    $printed = $false
    try {
        $printed = [SyntecEhmiNative]::PrintWindow($Handle, $hdc, 2)
    }
    finally {
        $graphics.ReleaseHdc($hdc)
        $graphics.Dispose()
    }

    try {
        $bitmap.Save($outputFull, [System.Drawing.Imaging.ImageFormat]::Png)
    }
    finally {
        $bitmap.Dispose()
    }

    [pscustomobject]@{
        path           = $outputFull
        width          = $width
        height         = $height
        printWindowOk  = $printed
    }
}

$diskC = Resolve-EhmiDiskC -Path $DiskCPath
$processBase = [IO.Path]::GetFileNameWithoutExtension($ProcessName)

if ([string]::IsNullOrWhiteSpace($ExePath)) {
    $ExePath = Join-Path $diskC 'OpenCNC\Bin\CncMon32.exe'
}
$ExePath = [IO.Path]::GetFullPath($ExePath)

$running = @(Get-Process -Name $processBase -ErrorAction SilentlyContinue)
if ($running.Count -gt 1 -and -not $Restart) {
    throw "Multiple $processBase processes are running. Use -Restart or close all but the target window."
}

if ($Restart) {
    foreach ($process in $running) {
        if ($process.MainWindowHandle -ne [IntPtr]::Zero) {
            [void]$process.CloseMainWindow()
        }
    }
    if ($running.Count -gt 0) {
        Start-Sleep -Seconds 2
    }
    foreach ($process in @(Get-Process -Name $processBase -ErrorAction SilentlyContinue)) {
        if (-not $process.HasExited) {
            Stop-Process -Id $process.Id -Force
        }
    }
    $running = @()
}

if ($running.Count -eq 0) {
    if (-not (Test-Path -LiteralPath $ExePath -PathType Leaf)) {
        throw "Executable not found: $ExePath"
    }
    $started = Start-Process -FilePath $ExePath -WorkingDirectory (Split-Path -Parent $ExePath) -PassThru
    $null = Wait-MainWindow -Process $started -Seconds $StartupWaitSeconds
    $process = $started
}
else {
    $process = $running | Select-Object -First 1
    $null = Wait-MainWindow -Process $process -Seconds $StartupWaitSeconds
    $processPath = $null
    try {
        $processPath = $process.Path
    }
    catch {
        $processPath = $null
    }
    if (-not [string]::IsNullOrWhiteSpace($processPath) -and
        -not (Test-PathInsideRoot -Path $processPath -Root $diskC)) {
        throw "The running $processBase is outside the requested DiskC: $processPath. Use -Restart to launch $ExePath, or pass the matching DiskC path."
    }
}

$process.Refresh()
$handle = $process.MainWindowHandle
if ($handle -eq [IntPtr]::Zero) {
    throw "No main window handle for $processBase."
}

[void][SyntecEhmiNative]::ShowWindow($handle, 9)
[void][SyntecEhmiNative]::SetForegroundWindow($handle)
Start-Sleep -Milliseconds 300

$keyMap = @{
    'F1'       = 0x70
    'F2'       = 0x71
    'F3'       = 0x72
    'F4'       = 0x73
    'F5'       = 0x74
    'F6'       = 0x75
    'F7'       = 0x76
    'F8'       = 0x77
    'F9'       = 0x78
    'F10'      = 0x79
    'F11'      = 0x7A
    'F12'      = 0x7B
    'ESC'      = 0x1B
    'TAB'      = 0x09
    'ENTER'    = 0x0D
    'SPACE'    = 0x20
    'LEFT'     = 0x25
    'UP'       = 0x26
    'RIGHT'    = 0x27
    'DOWN'     = 0x28
    'PAGEUP'   = 0x21
    'PAGEDOWN' = 0x22
    'HOME'     = 0x24
    'END'      = 0x23
}

$sentKeys = @()
if (-not [string]::IsNullOrWhiteSpace($Keys)) {
    $keyList = @($Keys -split '[,;\s]+' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    foreach ($key in $keyList) {
        $normalized = $key.Trim().ToUpperInvariant()
        if (-not $keyMap.ContainsKey($normalized)) {
            throw "Unsupported key: $key"
        }
        $vk = [IntPtr]$keyMap[$normalized]
        [void][SyntecEhmiNative]::ShowWindow($handle, 9)
        [void][SyntecEhmiNative]::SetForegroundWindow($handle)
        [void][SyntecEhmiNative]::PostMessage($handle, 0x0100, $vk, [IntPtr]::Zero)
        Start-Sleep -Milliseconds 60
        [void][SyntecEhmiNative]::PostMessage($handle, 0x0101, $vk, [IntPtr]::Zero)
        $sentKeys += $normalized
        Start-Sleep -Milliseconds $KeyDelayMs
    }
}

$capture = $null
if (-not [string]::IsNullOrWhiteSpace($CapturePath)) {
    $capture = Save-WindowCapture -Handle $handle -Path $CapturePath
}

$process.Refresh()
$result = [pscustomobject]@{
    schema      = 'syntec-ehmi-runtime-check/v1'
    checkedAt   = (Get-Date).ToString('o')
    diskC       = $diskC
    process     = [pscustomobject]@{
        name        = $process.ProcessName
        id          = $process.Id
        path        = $process.Path
        startedAt   = $process.StartTime.ToString('o')
        windowTitle = $process.MainWindowTitle
    }
    keys        = $sentKeys
    capture     = $capture
}

$json = $result | ConvertTo-Json -Depth 8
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

