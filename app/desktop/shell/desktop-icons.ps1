[CmdletBinding()]
param([ValidateSet('Snapshot','Apply','Restore','Status')][string] $Action = 'Status', [switch] $BinOnly)
$ErrorActionPreference = 'Stop'
$explorer = 'Software\Microsoft\Windows\CurrentVersion\Explorer'
$bin = '{645FF040-5081-101B-9F08-00AA002F954E}'
$registry = "$explorer\CLSID\$bin\DefaultIcon"
$desktop = [Environment]::GetFolderPath('DesktopDirectory')
$linkPath = Join-Path $desktop 'Codex - Sorvelune.lnk'
$backup = Join-Path $PSScriptRoot 'previous'
$snapshot = Join-Path $backup 'desktop-icons.json'
$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$hive = [Microsoft.Win32.Registry]::CurrentUser
$wsh = if (!$BinOnly) { New-Object -ComObject WScript.Shell }

function Get-Shortcut {
    if ($BinOnly -or !(Test-Path -LiteralPath $linkPath -PathType Leaf)) { return }
    $lnk = $wsh.CreateShortcut($linkPath)
    if ([IO.Path]::GetFileName($lnk.TargetPath) -ieq 'Sorvelune Launcher.exe' -and $lnk.Arguments -eq '--animated') {
        return $lnk
    }
}

function Read-State {
    $lnk = Get-Shortcut
    $shortcut = $null
    if ($lnk) { $shortcut = [ordered]@{ Target = $lnk.TargetPath; Icon = $lnk.IconLocation } }
    $key = $hive.OpenSubKey($registry)
    try {
        $values = foreach ($name in @('','empty','full')) {
            $exists = $null -ne $key -and $key.GetValueNames() -contains $name
            $kind = $null
            $value = $null
            if ($exists) {
                $kind = [string]$key.GetValueKind($name)
                if ($kind -notin 'String','ExpandString') { throw "Unexpected Recycle Bin icon value type: $kind" }
                $value = $key.GetValue($name,$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
            }
            [ordered]@{ Name=$name; Exists=$exists; Kind=$kind; Value=$value }
        }
        return [ordered]@{ Version=1; User=$sid; Shortcut=$shortcut; BinKeyExists=($null -ne $key); Values=@($values) }
    } finally { if ($key) { $key.Dispose() } }
}

function Read-Backup {
    $record = Get-Content -Raw -Encoding UTF8 -LiteralPath $snapshot | ConvertFrom-Json
    if ($record.Version -ne 1 -or $record.User -ne $sid -or $record.Values.Count -ne 3) {
        throw 'Missing or incompatible desktop icon backup.'
    }
    $names = @($record.Values | ForEach-Object { $_.Name })
    if (('','empty','full' | Where-Object { $_ -notin $names }) -or
        ($record.Values | Where-Object { $_.Exists -and $_.Kind -notin 'String','ExpandString' })) {
        throw 'Invalid Recycle Bin icon data in the backup.'
    }
    return $record
}

function Set-Icons($state) {
    $key = $hive.OpenSubKey($registry,$true)
    try {
        if (!$key -and $state.BinKeyExists) { $key = $hive.CreateSubKey($registry) }
        foreach ($entry in $state.Values) {
            if ($entry.Exists) { $key.SetValue($entry.Name,$entry.Value,[Microsoft.Win32.RegistryValueKind]($entry.Kind)) }
            elseif ($key) { $key.DeleteValue($entry.Name,$false) }
        }
        $removeKey = !$state.BinKeyExists -and $null -ne $key -and $key.ValueCount -eq 0 -and $key.SubKeyCount -eq 0
    } finally { if ($key) { $key.Dispose() } }
    if ($removeKey) { $hive.DeleteSubKey($registry,$false) }
    if ($BinOnly) { [SorveluneShellIcons]::Notify($null); return }
    $lnk = Get-Shortcut
    if ($state.Shortcut -and $lnk -and $lnk.TargetPath -eq $state.Shortcut.Target -and $lnk.IconLocation -ne $state.Shortcut.Icon) {
        $lnk.IconLocation = $state.Shortcut.Icon
        $lnk.Save()
    }
    [SorveluneShellIcons]::Notify($linkPath)
}

$work = Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) '.build\desktop\shell'
[IO.Directory]::CreateDirectory($work) | Out-Null
$originalTemp, $originalTmp = $env:TEMP, $env:TMP
$guard = [Threading.Mutex]::new($false, "Local\SorveluneDesktopIcons-$sid")
$held = $false
try {
    try { $held = $guard.WaitOne(10000) } catch [Threading.AbandonedMutexException] { $held = $true }
    if (!$held) { throw 'Another desktop icon command is running.' }
    $env:TEMP = $env:TMP = $work
    if (!('SorveluneShellIcons' -as [type])) { Add-Type -Path (Join-Path $PSScriptRoot 'ShellNotify.cs') }
    $current = Read-State
    if ($Action -eq 'Status') {
        [pscustomobject]@{
            ShortcutIcon = $current.Shortcut.Icon
            RecycleBinIcon = [SorveluneShellIcons]::IconLocation("::$bin")
            Saved = Test-Path -LiteralPath $snapshot
        }
        return
    }
    if ($Action -in 'Apply','Snapshot' -and !(Test-Path -LiteralPath $snapshot)) {
        [IO.Directory]::CreateDirectory($backup) | Out-Null
        $tempFile = Join-Path $work ('icons-' + [Guid]::NewGuid() + '.json')
        [IO.File]::WriteAllText($tempFile, ($current | ConvertTo-Json -Depth 5), [Text.UTF8Encoding]::new($false))
        [IO.File]::Move($tempFile, $snapshot)
    }
    $saved = Read-Backup
    if ($Action -eq 'Snapshot') { Write-Output $snapshot; return }
    $desired = $saved
    if ($Action -eq 'Apply') {
        $files = @('velvet-empty','velvet-full')
        if (!$BinOnly) { $files += 'sorvelune' }
        foreach ($file in $files) {
            if (!(Test-Path -LiteralPath (Join-Path $PSScriptRoot "$file.ico") -PathType Leaf)) { throw "Missing $file.ico" }
        }
        $desired = Read-State
        $desired.BinKeyExists = $true
        $full = ((New-Object -ComObject Shell.Application).NameSpace(10).Items().Count -gt 0)
        foreach ($entry in $desired.Values) {
            $part = $entry.Name
            if (!$part) { $part = if ($full) { 'full' } else { 'empty' } }
            $entry.Value = (Join-Path $PSScriptRoot "velvet-$part.ico") + ',0'
            $entry.Kind = 'ExpandString'
            $entry.Exists = $true
        }
        if ($desired.Shortcut -and $saved.Shortcut -and $desired.Shortcut.Target -eq $saved.Shortcut.Target) {
            $desired.Shortcut.Icon = (Join-Path $PSScriptRoot 'sorvelune.ico') + ',0'
        }
    }
    try { Set-Icons $desired }
    catch { Set-Icons $current; throw }
    Write-Output ("Desktop icons: " + $Action)
} finally {
    $env:TEMP, $env:TMP = $originalTemp, $originalTmp
    if ($held) { $guard.ReleaseMutex() }
    $guard.Dispose()
}
