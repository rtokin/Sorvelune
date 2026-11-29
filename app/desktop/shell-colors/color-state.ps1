[CmdletBinding()]
param(
    [ValidateSet('Backup','Capture','Restore','Apply','Preset','Status')][string]$Action = 'Status',
    [ValidateSet('Keep','Dark','Light')][string]$AppsMode = 'Keep'
)

$ErrorActionPreference = 'Stop'
$registry = [Microsoft.Win32.Registry]::CurrentUser
$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$previous = Join-Path $PSScriptRoot 'previous'
$beforeFile = Join-Path $previous 'before.json'
$afterFile = Join-Path $previous 'after.json'
$themeCopy = Join-Path $previous 'before.theme'
$appsModeFile = Join-Path $previous 'apps-mode.json'
$personalizeKey = 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
$scratch = Join-Path (Split-Path (Split-Path $PSScriptRoot)) '.build\desktop\colors'
$mapping = [ordered]@{
    'Software\Microsoft\Windows\CurrentVersion\Explorer\Accent' = @('AccentPalette','StartColorMenu','AccentColorMenu','MotionAccentId_v1.00')
    'Software\Microsoft\Windows\DWM' = @('ColorizationColor','ColorizationColorBalance','ColorizationAfterglow','ColorizationAfterglowBalance','ColorizationBlurBalance','ColorizationGlassAttribute','EnableWindowColorization','AccentColor','AccentColorInactive','ColorPrevalence')
    'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' = @('ColorPrevalence','AutoColorization')
    'Software\Microsoft\Windows\CurrentVersion\Themes\History\Colors' = @(0..7 | ForEach-Object { "ColorHistory$_" })
    'Control Panel\Desktop' = @('AutoColorization')
    'Software\Microsoft\Windows\CurrentVersion\Themes' = @('ColorSetFromTheme')
}
$themeNames = 'AutoColorization','ColorizationColor'
$presetValues = @{
    'AccentPalette' = '8cnlAN+oxAC+bYkAsldzAJZEWgByLDoASRAVAIgXmAA='
    'StartColorMenu' = -10861418
    'AccentColorMenu' = -9481299
    'AccentColor' = -9481299
    'ColorizationColor' = -995273873
    'ColorizationAfterglow' = -995273873
    'ColorPrevalence' = 1
    'AutoColorization' = 0
}

function Get-Selection {
    $themeKey = $registry.OpenSubKey('Software\Microsoft\Windows\CurrentVersion\Themes')
    try { $themePath = if ($themeKey) { $themeKey.GetValue('CurrentTheme') } }
    finally { if ($themeKey) { $themeKey.Dispose() } }
    $rows = foreach ($path in $mapping.Keys) {
        $key = $registry.OpenSubKey($path)
        try {
            foreach ($name in $mapping[$path]) {
                $kind = $null
                $value = $null
                if ($key -and $key.GetValueNames() -contains $name) {
                    $kind = $key.GetValueKind($name).ToString()
                    $value = $key.GetValue($name,$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
                    if ($kind -eq 'Binary') { $value = [Convert]::ToBase64String($value) }
                }
                [pscustomobject]@{Key=$path; Name=$name; Kind=$kind; Value=$value}
            }
        } finally { if ($key) { $key.Dispose() } }
    }
    [pscustomobject]@{Version=1; User=$sid; ThemePath=$themePath; Fields=(Get-Fields $themePath); Values=@($rows)}
}

function Get-Fields($file) {
    $fields = [ordered]@{}
    foreach ($name in $themeNames) {
        $fields[$name] = if ($file -and [IO.File]::Exists($file)) {
            [Sorvelune.Colors.DesktopColor]::ReadField($file,$name)
        } else { $null }
    }
    [pscustomobject]$fields
}

function Save-New($data,[string]$destination) {
    $tmp = Join-Path $scratch ([Guid]::NewGuid().ToString('N') + '.json')
    [IO.File]::WriteAllText($tmp,($data | ConvertTo-Json -Depth 5),[Text.UTF8Encoding]::new($false))
    [IO.File]::Move($tmp,$destination)
}

function Read-Snapshot($path) {
    $data = Get-Content -Raw -Encoding UTF8 -LiteralPath $path | ConvertFrom-Json
    if ($data.Version -ne 1 -or $data.User -ne $sid) { throw 'Unexpected snapshot or Windows user.' }
    if (!$data.PSObject.Properties['Fields']) {
        if ($path -ne $beforeFile -or ![IO.File]::Exists($themeCopy)) { throw 'Missing original theme snapshot.' }
        $data | Add-Member NoteProperty Fields (Get-Fields $themeCopy)
    }
    $i = 0
    foreach ($key in $mapping.Keys) {
        foreach ($name in $mapping[$key]) {
            $row = $data.Values[$i++]
            if ($row.Key -ne $key -or $row.Name -ne $name -or ($null -ne $row.Kind -and $row.Kind -notin 'DWord','Binary')) {
                throw 'Invalid color snapshot record.'
            }
            if ($row.Kind -eq 'DWord') { [void][int]$row.Value }
            if ($row.Kind -eq 'Binary') { [void][Convert]::FromBase64String($row.Value) }
        }
    }
    if ($i -ne $data.Values.Count) { throw 'Wrong number of color snapshot records.' }
    if ($data.Fields.ColorizationColor -and $data.Fields.ColorizationColor -notmatch '^(0x)?[a-fA-F0-9]{8}$') { throw 'Invalid theme color.' }
    if ($data.Fields.AutoColorization -and $data.Fields.AutoColorization -notin '0','1') { throw 'Invalid automatic color mode.' }
    return $data
}

function Set-Entry($row) {
    $key = $registry.OpenSubKey($row.Key,$true)
    try {
        if ($null -eq $row.Kind) { if ($key) { $key.DeleteValue($row.Name,$false) }; return }
        if (!$key) { $key = $registry.CreateSubKey($row.Key) }
        if ($row.Kind -eq 'Binary') {
            $key.SetValue($row.Name,[Convert]::FromBase64String($row.Value),[Microsoft.Win32.RegistryValueKind]::Binary)
        } else { $key.SetValue($row.Name,[int]$row.Value,[Microsoft.Win32.RegistryValueKind]::DWord) }
    } finally { if ($key) { $key.Dispose() } }
}

function Test-Same($a,$b) { return ($a.Kind -eq $b.Kind -and $a.Value -eq $b.Value) }

function Get-AppsMode {
    $key = $registry.OpenSubKey($personalizeKey)
    try {
        $row = [pscustomobject]@{Key=$personalizeKey; Name='AppsUseLightTheme'; Kind=$null; Value=$null}
        if ($key -and $key.GetValueNames() -contains $row.Name) {
            $row.Kind = $key.GetValueKind($row.Name).ToString()
            $row.Value = $key.GetValue($row.Name)
            if ($row.Kind -ne 'DWord' -or $row.Value -notin 0,1) { throw 'Unrecognized Windows app color mode.' }
        }
        return $row
    } finally { if ($key) { $key.Dispose() } }
}

function Read-AppsBackup {
    $saved = [IO.File]::ReadAllText($appsModeFile) | ConvertFrom-Json -ErrorAction Stop
    if ($saved.Version -ne 1 -or $saved.User -ne $sid -or !$saved.PSObject.Properties['Value'] -or
        ($null -ne $saved.Value -and (($saved.Value -isnot [int] -and $saved.Value -isnot [long]) -or $saved.Value -notin 0,1))) {
        throw 'Invalid Windows app color backup.'
    }
    return [pscustomobject]@{Key=$personalizeKey; Name='AppsUseLightTheme'; Kind=$(if ($null -ne $saved.Value) {'DWord'}); Value=$saved.Value}
}

function Test-Managed($old, $new, [bool]$preset) {
    if (!$preset) { return !(Test-Same $old $new) }
    return $presetValues.ContainsKey($new.Name) -and ($new.Name -ne 'AutoColorization' -or $null -ne $new.Kind)
}

$guard = [Threading.Mutex]::new($false,"Local\SorveluneWindowsColors-$sid")
$held = $false
$oldTemp,$oldTmp = $env:TEMP,$env:TMP
try {
    try { $held = $guard.WaitOne(12000) } catch [Threading.AbandonedMutexException] { $held = $true }
    if (!$held) { throw 'Another shell color operation is running.' }
    [void][IO.Directory]::CreateDirectory($scratch)
    $env:TEMP = $env:TMP = $scratch
    if (!('Sorvelune.Colors.DesktopColor' -as [type])) { Add-Type -Path (Join-Path $PSScriptRoot 'ColorSignal.cs') }
    $current = Get-Selection
    if ($Action -eq 'Status') { $current | ConvertTo-Json -Depth 4; return }
    if ($Action -eq 'Backup') {
        if (![IO.File]::Exists($beforeFile)) {
            [void][IO.Directory]::CreateDirectory($previous)
            if ($current.ThemePath -and [IO.File]::Exists($current.ThemePath)) { [IO.File]::Copy($current.ThemePath,$themeCopy,$true) }
            Save-New $current $beforeFile
        }
        [void](Read-Snapshot $beforeFile)
        Write-Output $beforeFile
        return
    }
    $before = Read-Snapshot $beforeFile
    if ($Action -eq 'Preset') {
        if (![IO.File]::Exists($afterFile)) {
            foreach ($entry in $current.Values) {
                if (!$presetValues.ContainsKey($entry.Name)) { continue }
                if ($entry.Name -eq 'AutoColorization' -and $null -eq $entry.Kind) { continue }
                $entry.Kind = if ($entry.Name -eq 'AccentPalette') { 'Binary' } else { 'DWord' }
                $entry.Value = $presetValues[$entry.Name]
            }
            $current | Add-Member NoteProperty Preset $true
            Save-New $current $afterFile
        }
        $Action = 'Apply'
        $current = Get-Selection
    }
    if ($Action -eq 'Capture') {
        if ([IO.File]::Exists($afterFile)) { throw 'A completed color snapshot is already present.' }
        $changed = for ($i=0; $i -lt $current.Values.Count; $i++) {
            if (!(Test-Same $current.Values[$i] $before.Values[$i])) { $current.Values[$i].Name }
        }
        if ('AccentPalette' -notin $changed) { throw 'Windows has not changed its accent palette.' }
        Save-New $current $afterFile
        $changed
        return
    }
    $after = Read-Snapshot $afterFile
    $isPreset = $after.Preset -eq $true
    $target = if ($Action -eq 'Restore') { $before } else { $after }
    $themeDir = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Themes')) + '\'
    $sameTheme = $current.ThemePath -and $current.ThemePath -eq $before.ThemePath -and $current.ThemePath -eq $after.ThemePath -and
        [IO.Path]::GetFullPath($current.ThemePath).StartsWith($themeDir,[StringComparison]::OrdinalIgnoreCase) -and [IO.File]::Exists($current.ThemePath)
    $changedRows = @()
    $changedFields = @()
    $manageApps = if ($Action -eq 'Restore') { [IO.File]::Exists($appsModeFile) } else { $AppsMode -ne 'Keep' }
    $changedApps = $false
    if ($manageApps) {
        $currentApps = Get-AppsMode
        if (![IO.File]::Exists($appsModeFile)) {
            Save-New ([ordered]@{Version=1; User=$sid; Value=$currentApps.Value}) $appsModeFile
        }
        $targetApps = Read-AppsBackup
        if ($Action -ne 'Restore') {
            $targetApps.Kind = 'DWord'
            $targetApps.Value = [int]($AppsMode -eq 'Light')
        }
    }
    try {
        for ($i=0; $i -lt $current.Values.Count; $i++) {
            if (!(Test-Managed $before.Values[$i] $after.Values[$i] $isPreset) -or (Test-Same $current.Values[$i] $target.Values[$i])) { continue }
            $changedRows += $i
            Set-Entry $target.Values[$i]
        }
        if ($sameTheme) {
            foreach ($name in $themeNames) {
                if ($before.Fields.$name -eq $after.Fields.$name -or $current.Fields.$name -eq $target.Fields.$name) { continue }
                $changedFields += $name
                [Sorvelune.Colors.DesktopColor]::WriteField($current.ThemePath,$name,$target.Fields.$name)
            }
        }
        if ($manageApps -and !(Test-Same $currentApps $targetApps)) {
            $changedApps = $true
            Set-Entry $targetApps
        }
        if ($changedRows.Count -or $changedFields.Count -or $changedApps) { [Sorvelune.Colors.DesktopColor]::Refresh() }
        $actual = Get-Selection
        # The desktop window manager can recalculate its two legacy color values
        # while Explorer processes the palette change. Preserve the captured pair.
        for ($i=0; $i -lt $actual.Values.Count; $i++) {
            $entry = $target.Values[$i]
            if ($entry.Key -eq 'Software\Microsoft\Windows\DWM' -and $entry.Name -in 'ColorizationColor','ColorizationAfterglow' -and (Test-Managed $before.Values[$i] $after.Values[$i] $isPreset) -and !(Test-Same $actual.Values[$i] $entry)) {
                if ($i -notin $changedRows) { $changedRows += $i }
                Set-Entry $entry
            }
        }
        $actual = Get-Selection
        for ($i=0; $i -lt $current.Values.Count; $i++) {
            if ((Test-Managed $before.Values[$i] $after.Values[$i] $isPreset) -and !(Test-Same $actual.Values[$i] $target.Values[$i])) { throw "Windows did not retain $($target.Values[$i].Name)." }
        }
        foreach ($name in $changedFields) { if ($actual.Fields.$name -ne $target.Fields.$name) { throw "Could not set theme field $name." } }
        if ($manageApps -and !(Test-Same (Get-AppsMode) $targetApps)) { throw 'Windows did not retain the selected app color mode.' }
        if ($manageApps -and $Action -eq 'Restore') { [IO.File]::Delete($appsModeFile) }
        Write-Output "$Action finished. Changed registry entries: $($changedRows.Count), theme fields: $($changedFields.Count)."
    } catch {
        $fault = $_
        foreach ($i in $changedRows) { Set-Entry $current.Values[$i] }
        foreach ($name in $changedFields) { [Sorvelune.Colors.DesktopColor]::WriteField($current.ThemePath,$name,$current.Fields.$name) }
        if ($changedApps) { Set-Entry $currentApps }
        [Sorvelune.Colors.DesktopColor]::Refresh()
        throw $fault
    }
} finally {
    $env:TEMP,$env:TMP = $oldTemp,$oldTmp
    if ($held) { $guard.ReleaseMutex() }
    $guard.Dispose()
}
