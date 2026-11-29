[CmdletBinding()]
param([ValidateSet('Install','Restore')][string]$Action = 'Install')

$ErrorActionPreference = 'Stop'
$installed = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Sorvelune\WindowsKit'
$statePath = Join-Path $installed 'installation.json'
$desktop = [Environment]::GetFolderPath('DesktopDirectory')
$shortcutPath = Join-Path $desktop 'Codex - Sorvelune.lnk'
$userId = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$personalize = 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
$registry = [Microsoft.Win32.Registry]::CurrentUser
$wsh = New-Object -ComObject WScript.Shell

function Read-WindowsMode {
    $key = $registry.OpenSubKey($personalize)
    try {
        if ($key) {
            $value = $key.GetValue('SystemUsesLightTheme',$null)
            if ($null -ne $value -and $value -notin 0,1) { throw 'Unrecognized Windows color mode.' }
            return $value
        }
    } finally { if ($key) { $key.Dispose() } }
}

function Set-WindowsMode($value) {
    if ((Read-WindowsMode) -eq $value) { return }
    $key = $registry.CreateSubKey($personalize)
    try {
        if ($null -eq $value) { $key.DeleteValue('SystemUsesLightTheme',$false) }
        else { $key.SetValue('SystemUsesLightTheme',[int]$value,[Microsoft.Win32.RegistryValueKind]::DWord) }
    } finally { $key.Dispose() }
    [Sorvelune.Colors.DesktopColor]::Refresh()
}

function Save-State($state) {
    $staged = Join-Path $installed ('state-' + [Guid]::NewGuid().ToString('N') + '.tmp')
    [IO.File]::WriteAllText($staged,($state | ConvertTo-Json),[Text.UTF8Encoding]::new($false))
    if ([IO.File]::Exists($statePath)) { [IO.File]::Replace($staged,$statePath,[NullString]::Value) }
    else { [IO.File]::Move($staged,$statePath) }
}

function Copy-Package([string]$from, [string]$to) {
    [void][IO.Directory]::CreateDirectory($to)
    if ([IO.File]::GetAttributes($to) -band [IO.FileAttributes]::ReparsePoint) { throw 'The installation folder points to another location.' }
    foreach ($item in Get-ChildItem -LiteralPath $from -Force) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'The package contains a link instead of a file.' }
        $destination = Join-Path $to $item.Name
        if ($item.PSIsContainer) { Copy-Package $item.FullName $destination; continue }
        if ([IO.File]::Exists($destination)) {
            if ((Get-FileHash -LiteralPath $item.FullName).Hash -eq (Get-FileHash -LiteralPath $destination).Hash) { continue }
        }
        if ((Test-Path -LiteralPath $destination) -and ((Get-Item -LiteralPath $destination -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw 'The installed path is not a regular file.'
        }
        $temporary = [IO.Path]::Combine($to,([Guid]::NewGuid().ToString('N') + '.tmp'))
        [IO.File]::Copy($item.FullName,$temporary)
        if ([IO.File]::Exists($destination)) { [IO.File]::Replace($temporary,$destination,[NullString]::Value) }
        else { [IO.File]::Move($temporary,$destination) }
    }
}

function Set-Launcher {
    $link = $wsh.CreateShortcut($shortcutPath)
    if ([IO.File]::Exists($shortcutPath) -and ($link.TargetPath -ne $launcher -or $link.Arguments -ne '--animated')) {
        throw 'The desktop already contains a different shortcut named Codex - Sorvelune.'
    }
    $link.TargetPath = $launcher
    $link.Arguments = '--animated'
    $link.WorkingDirectory = Split-Path $launcher
    $link.IconLocation = (Join-Path $shellRoot 'shell\sorvelune.ico') + ',0'
    $link.Description = 'Sorvelune / Codex'
    $link.Save()
    [SorveluneShellIcons]::Notify($shortcutPath)
}

function Restore-Settings {
    if (Test-Path -LiteralPath (Join-Path $shellRoot 'shell-colors\previous\after.json')) {
        & $colors -Action Restore
    }
    Set-WindowsMode $state.WindowsLight
    if (Test-Path -LiteralPath (Join-Path $shellRoot 'shell\previous\desktop-icons.json')) {
        & $icons -Action Restore -BinOnly
    }
    if ($state.Wallpaper -and (Test-Path -LiteralPath (Join-Path $shellRoot 'previous\desktop.json'))) {
        & $wallpaper -Action Restore | Out-Null
    }
    if ([IO.File]::Exists($shortcutPath)) {
        $link = $wsh.CreateShortcut($shortcutPath)
        if ($link.TargetPath -eq $launcher -and $link.Arguments -eq '--animated') { [IO.File]::Delete($shortcutPath) }
    }
    if ($state.Active -and [IO.File]::Exists($helper)) {
        $running = Get-Process -Name 'Sorvelune Backdrop' -ErrorAction SilentlyContinue |
            Where-Object { $_.Path -eq $helper } | Select-Object -First 1
        if ($running) {
            $stop = Start-Process -FilePath $helper -ArgumentList '--stop' -WindowStyle Hidden -PassThru
            if (!$stop.WaitForExit(5000) -or $stop.ExitCode -ne 0 -or !$running.WaitForExit(5000)) {
                throw 'The chat wallpaper helper did not stop.'
            }
        }
    }
    $state.Active = $false
    Save-State $state
}

if ([Environment]::OSVersion.Version.Build -lt 19041) { throw 'This kit requires Windows 10 build 19041 or newer.' }
$architecture = if ($env:PROCESSOR_ARCHITEW6432) { $env:PROCESSOR_ARCHITEW6432 } else { $env:PROCESSOR_ARCHITECTURE }
$rid = switch ($architecture) {
    'AMD64' { 'win-x64' }
    'ARM64' { 'win-arm64' }
    default { throw 'This kit requires 64-bit Windows (x64 or ARM64).' }
}

$shellRoot = Join-Path $installed 'desktop'
$wallpaper = Join-Path $shellRoot 'desktop.ps1'
$icons = Join-Path $shellRoot 'shell\desktop-icons.ps1'
$colors = Join-Path $shellRoot 'shell-colors\color-state.ps1'
$launcher = Join-Path $installed 'launcher\Sorvelune Launcher.exe'
$helper = Join-Path $installed 'launcher\Sorvelune Backdrop.exe'
$mutex = [Threading.Mutex]::new($false,"Local\SorveluneWindowsKit-$userId")
$locked = $false
try {
    try { $locked = $mutex.WaitOne(10000) } catch [Threading.AbandonedMutexException] { $locked = $true }
    if (!$locked) { throw 'Another Sorvelune setup command is running.' }

    $state = $null
    if ([IO.File]::Exists($statePath)) {
        $state = [IO.File]::ReadAllText($statePath) | ConvertFrom-Json
        if ($state.Version -ne 1 -or $state.User -ne $userId -or $state.WindowsLight -notin @($null,0,1) -or
            $state.Active -isnot [bool] -or $state.Wallpaper -isnot [bool]) { throw 'Invalid installation record.' }
    }
    if ($Action -eq 'Restore' -and !$state) { throw 'This Windows account has no installation to restore.' }
    if ($Action -eq 'Install') {
        if ([IO.File]::Exists($shortcutPath)) {
            $link = $wsh.CreateShortcut($shortcutPath)
            if (!$state -or $link.TargetPath -ne $launcher -or $link.Arguments -ne '--animated') {
                throw 'Rename the existing Codex - Sorvelune shortcut before installing.'
            }
        }
        $payload = Join-Path $PSScriptRoot 'payload'
        $native = Join-Path $payload $rid
        if (!(Test-Path -LiteralPath (Join-Path $native 'Sorvelune Launcher.exe') -PathType Leaf)) { throw 'The installer payload is incomplete.' }
        Copy-Package (Join-Path $payload 'common') $installed
        Copy-Package $native (Split-Path $launcher)
        Copy-Item -LiteralPath $PSCommandPath -Destination (Join-Path $installed 'Setup.ps1') -Force
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Restore.cmd') -Destination (Join-Path $installed 'Restore.cmd') -Force
    }
    if (!('Sorvelune.Colors.DesktopColor' -as [type])) {
        $scratch = Join-Path $installed '.build'
        [void][IO.Directory]::CreateDirectory($scratch)
        $oldTemp,$oldTmp = $env:TEMP,$env:TMP
        try {
            $env:TEMP=$env:TMP=$scratch
            Add-Type -Path (Join-Path $shellRoot 'shell-colors\ColorSignal.cs')
        } finally { $env:TEMP,$env:TMP=$oldTemp,$oldTmp }
    }

    if ($Action -eq 'Restore') {
        Restore-Settings
        Write-Output 'Original Windows appearance restored.'
        return
    }

    $screen = & $wallpaper -Action Status | ConvertFrom-Json
    if (!$state) {
        $static = ($null -eq $screen.BackgroundType -or $screen.BackgroundType -eq 0) -and !($screen.Status -band 6) -and
            !($screen.Screens | Where-Object { !$_.File })
        $state = [pscustomobject]@{Version=1; User=$userId; Active=$false; Wallpaper=[bool]$static; WindowsLight=(Read-WindowsMode)}
        Save-State $state
    }
    & $icons -Action Snapshot | Out-Null
    & $colors -Action Backup | Out-Null
    if ($state.Wallpaper) { & $wallpaper -Action Backup | Out-Null }

    $wasActive = $state.Active
    try {
        if ($state.Wallpaper) { & $wallpaper -Action Apply | Out-Null }
        else { Write-Warning 'The current wallpaper mode is retained (slideshow, Spotlight, or solid color).' }

        Set-WindowsMode 0
        & $colors -Action Preset
        & $icons -Action Apply -BinOnly
        Set-Launcher
        $state.Active = $true
        Save-State $state
    } catch {
        $failure = $_
        if (!$wasActive) {
            try { Restore-Settings }
            catch { Write-Warning "Rollback needs attention: $($_.Exception.Message). Run Restore.cmd again." }
        }
        throw $failure
    }
    Write-Output 'Installed. Use the Codex - Sorvelune desktop shortcut.'
    if ((Get-Command Get-AppxPackage -ErrorAction SilentlyContinue) -and !(Get-AppxPackage -Name OpenAI.Codex -ErrorAction SilentlyContinue)) {
        Write-Warning 'Install the official ChatGPT desktop app with Codex before using the shortcut.'
    }
    Write-Output "To restore Windows, run Restore.cmd. Settings are saved in $installed."
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
