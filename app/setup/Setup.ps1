[CmdletBinding()]
param(
    [ValidateSet('Install','Restore','Reset')][string]$Action = 'Install',
    [ValidateSet('Windows','Codex','Both')][string]$Component = 'Both',
    [ValidateSet('Keep','Dark','Light')][string]$AppsMode = 'Keep',
    [ValidateSet('Dark','Light')][string]$Palette = 'Dark'
)

$ErrorActionPreference = 'Stop'
$installed = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Sorvelune\WindowsKit'
$statePath = Join-Path $installed 'installation.json'
$desktop = [Environment]::GetFolderPath('DesktopDirectory')
$shortcutPath = Join-Path $desktop 'Codex - Krul Tepes.lnk'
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

function Test-OwnShortcut([string]$path) {
    if (![IO.File]::Exists($path)) { return $false }
    $link = $wsh.CreateShortcut($path)
    return ($link.TargetPath -eq $launcher -and $link.Arguments -eq '--animated')
}

function Set-Launcher {
    if ([IO.File]::Exists($shortcutPath) -and !(Test-OwnShortcut $shortcutPath)) {
        throw 'Rename the existing Codex - Krul Tepes shortcut before installing.'
    }
    $link = $wsh.CreateShortcut($shortcutPath)
    $link.TargetPath = $launcher
    $link.Arguments = '--animated'
    $link.WorkingDirectory = Split-Path $launcher
    $link.IconLocation = (Join-Path (Split-Path $launcher) 'sorvelune.ico') + ',0'
    $link.Description = 'Codex / Krul Tepes'
    $link.Save()
    if (Test-OwnShortcut $oldShortcut) { [IO.File]::Delete($oldShortcut) }
}

function Stop-Backdrop {
    $running = @(Get-Process -Name 'Sorvelune Backdrop' -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $helper })
    if (!$running.Count) { return }
    $stop = Start-Process -FilePath $helper -ArgumentList '--stop' -WindowStyle Hidden -PassThru
    if (!$stop.WaitForExit(5000) -or $stop.ExitCode -ne 0) { throw 'Could not stop the Codex backdrop.' }
    foreach ($process in $running) {
        if (!$process.WaitForExit(5000)) { throw 'Close Codex and try again.' }
    }
}

function Restore-Codex {
    Stop-Backdrop
    if ([IO.File]::Exists($appearance)) { & $appearance -Action Restore }
    foreach ($path in $shortcutPath,$oldShortcut) {
        if (Test-OwnShortcut $path) { [IO.File]::Delete($path) }
    }
    $state.Codex = $false
    Save-State $state
}

function Restore-Windows {
    if (Test-Path -LiteralPath (Join-Path $shellRoot 'shell-colors\previous\after.json')) { & $colors -Action Restore }
    Set-WindowsMode $state.WindowsLight
    if (Test-Path -LiteralPath (Join-Path $shellRoot 'shell\previous\desktop-icons.json')) { & $icons -Action Restore -BinOnly }
    if ($state.Wallpaper -and (Test-Path -LiteralPath (Join-Path $shellRoot 'previous\desktop.json'))) {
        & $wallpaper -Action Restore | Out-Null
    }
    $state.Windows = $false
    Save-State $state
}

function Archive-WindowsBackup($screen) {
    $previous = (Join-Path $shellRoot 'previous') + '\'
    if ($state.Wallpaper) {
        # A restored monitor can still be reading the only surviving copy of its photo.
        foreach ($monitor in $screen.Screens) {
            if (!$monitor.File.StartsWith($previous,[StringComparison]::OrdinalIgnoreCase)) { continue }
            $file = Get-Item -LiteralPath $monitor.File
            $folder = Join-Path $installed 'restored-wallpapers'
            [void][IO.Directory]::CreateDirectory($folder)
            $hash = (Get-FileHash -LiteralPath $file.FullName).Hash
            $stable = Join-Path $folder ($hash + $file.Extension)
            if (![IO.File]::Exists($stable)) { [IO.File]::Copy($file.FullName,$stable) }
            if ((Get-FileHash -LiteralPath $stable).Hash -ne $hash) { throw 'The restored wallpaper copy is damaged.' }
            $shell = [Sorvelune.Desktop.Wallpaper]::new()
            try {
                $shell.Set($monitor.Id,$stable)
                $actual = $shell.Screens() | Where-Object Id -eq $monitor.Id
                if ($actual.File -ne $stable) { throw 'Windows did not confirm the restored wallpaper path.' }
            } finally { $shell.Dispose() }
        }
    }
    $archive = Join-Path $installed ('previous-sessions\' + [Guid]::NewGuid().ToString('N'))
    foreach ($part in 'previous','shell\previous','shell-colors\previous') {
        if ($part -eq 'previous' -and !$state.Wallpaper) { continue }
        $source = Join-Path $shellRoot $part
        if (Test-Path -LiteralPath $source -PathType Container) {
            $target = Join-Path $archive $part
            [void][IO.Directory]::CreateDirectory((Split-Path $target))
            [IO.Directory]::Move($source,$target)
        }
    }
}

function Install-Windows {
    Copy-Package (Join-Path $payload 'common\desktop') $shellRoot
    if (!('Sorvelune.Colors.DesktopColor' -as [type])) { Add-Type -Path (Join-Path $shellRoot 'shell-colors\ColorSignal.cs') }
    $fresh = !$state.Windows
    if ($fresh) {
        $screen = & $wallpaper -Action Status | ConvertFrom-Json
        $state.Wallpaper = [bool](($null -eq $screen.BackgroundType -or $screen.BackgroundType -eq 0) -and
            !($screen.Status -band 6) -and !($screen.Screens | Where-Object { !$_.File }))
        Archive-WindowsBackup $screen
        $state.WindowsLight = Read-WindowsMode
        & $icons -Action Snapshot -BinOnly | Out-Null
        & $colors -Action Backup | Out-Null
        if ($state.Wallpaper) { & $wallpaper -Action Backup | Out-Null }
        $state.Windows = $true
        Save-State $state
    }
    try {
        if ($state.Wallpaper) { & $wallpaper -Action Apply | Out-Null }
        Set-WindowsMode 0
        & $colors -Action Preset -AppsMode $AppsMode
        & $icons -Action Apply -BinOnly
    } catch {
        $failure = $_
        if ($fresh) { Restore-Windows }
        throw $failure
    }
}

function Install-Codex {
    if ([IO.File]::Exists($shortcutPath) -and !(Test-OwnShortcut $shortcutPath)) {
        throw 'Rename the existing Codex - Krul Tepes shortcut before installing.'
    }
    Stop-Backdrop
    Copy-Package (Join-Path $payload $rid) (Split-Path $launcher)
    Copy-Package (Join-Path $PSScriptRoot 'themes') (Split-Path $appearance)
    Copy-Item -LiteralPath (Join-Path $payload 'common\desktop\shell\sorvelune.ico') -Destination (Join-Path (Split-Path $launcher) 'sorvelune.ico') -Force

    $fresh = !$state.Codex
    $state.Codex = $true
    Save-State $state
    try {
        & $appearance -Action Apply -Palette $Palette
        Set-Launcher
        if ($Action -eq 'Reset') {
            $custom = Join-Path $installed 'custom'
            if ([IO.Directory]::Exists($custom)) {
                $saved = Join-Path $installed 'custom-backups'
                [void][IO.Directory]::CreateDirectory($saved)
                [IO.Directory]::Move($custom,(Join-Path $saved ([Guid]::NewGuid().ToString('N'))))
            }
            [IO.File]::Delete((Join-Path (Split-Path $launcher) 'wallpaper.disabled'))
        }
    } catch {
        $failure = $_
        if ($fresh) { Restore-Codex }
        throw $failure
    }
}

if ([Environment]::OSVersion.Version.Build -lt 19041) { throw 'Windows 10 build 19041 or newer is required.' }
$architecture = if ($env:PROCESSOR_ARCHITEW6432) { $env:PROCESSOR_ARCHITEW6432 } else { $env:PROCESSOR_ARCHITECTURE }
$rid = switch ($architecture) {
    'AMD64' { 'win-x64' }
    'ARM64' { 'win-arm64' }
    default { throw '64-bit Windows (x64 or ARM64) is required.' }
}
$shellRoot = Join-Path $installed 'desktop'
$wallpaper = Join-Path $shellRoot 'desktop.ps1'
$icons = Join-Path $shellRoot 'shell\desktop-icons.ps1'
$colors = Join-Path $shellRoot 'shell-colors\color-state.ps1'
$launcher = Join-Path $installed 'launcher\Sorvelune Launcher.exe'
$helper = Join-Path $installed 'launcher\Sorvelune Backdrop.exe'
$oldShortcut = Join-Path $desktop 'Codex - Sorvelune.lnk'
$appearance = Join-Path $installed 'themes\codex-appearance.ps1'
$payload = Join-Path $PSScriptRoot 'payload'
$windowsSelected = $Component -in 'Both','Windows'
$codexSelected = $Component -in 'Both','Codex'
$mutex = [Threading.Mutex]::new($false,"Local\SorveluneWindowsKit-$userId")
$locked = $false
try {
    try { $locked = $mutex.WaitOne(10000) } catch [Threading.AbandonedMutexException] { $locked = $true }
    if (!$locked) { throw 'Another Sorvelune setup command is running.' }
    $state = [pscustomobject]@{ Version=2; User=$userId; Windows=$false; Codex=$false; Wallpaper=$false; WindowsLight=$null }
    if ([IO.File]::Exists($statePath)) {
        $record = [IO.File]::ReadAllText($statePath) | ConvertFrom-Json
        if ($record.User -ne $userId -or $record.WindowsLight -notin @($null,0,1) -or $record.Wallpaper -isnot [bool]) {
            throw 'Invalid installation record.'
        }
        if ($record.Version -eq 2 -and $record.Windows -is [bool] -and $record.Codex -is [bool]) { $state = $record }
        elseif ($record.Version -eq 1 -and $record.Active -is [bool]) {
            $state.Windows = $state.Codex = $record.Active
            $state.WindowsLight = $record.WindowsLight
            $state.Wallpaper = $record.Wallpaper
        } else { throw 'Unsupported installation record.' }
    }
    if ($Action -eq 'Restore') {
        if ($codexSelected -and $state.Codex) { Restore-Codex }
        if ($windowsSelected -and $state.Windows) {
            if (!('Sorvelune.Colors.DesktopColor' -as [type])) { Add-Type -Path (Join-Path $shellRoot 'shell-colors\ColorSignal.cs') }
            Restore-Windows
        }
        return
    }
    [void][IO.Directory]::CreateDirectory($installed)
    foreach ($name in 'Setup.ps1','Restore.cmd') {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $name) -Destination (Join-Path $installed $name) -Force
    }
    Copy-Package (Join-Path $PSScriptRoot 'Licenses') (Join-Path $installed 'licenses')
    $newCodex = !$state.Codex
    if ($codexSelected) { Install-Codex }
    if ($windowsSelected) {
        try { Install-Windows }
        catch {
            $failure = $_
            if ($codexSelected -and $newCodex) { Restore-Codex }
            throw $failure
        }
    }
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
