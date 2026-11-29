[CmdletBinding()]
param(
    [ValidateSet('Status','Backup','Apply','Restore')]
    [string] $Action = 'Status',
    [string] $Image
)

$ErrorActionPreference = 'Stop'
$previous = Join-Path $PSScriptRoot 'previous'
$manifest = Join-Path $previous 'desktop.json'
$scratch = Join-Path (Split-Path $PSScriptRoot) '.build\desktop'
[void][IO.Directory]::CreateDirectory($scratch)
$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value

function Get-ImageHash([string] $path) {
    $stream = [IO.File]::OpenRead($path)
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','') }
    finally { $sha.Dispose(); $stream.Dispose() }
}

function Get-DesktopState {
    $screens = @($shell.Screens())
    if (!$screens.Count) { throw 'Windows did not return any attached monitors.' }
    $kind = (Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Wallpapers' -ErrorAction SilentlyContinue).BackgroundType
    [pscustomobject]@{
        Position = $shell.Position; BackgroundColor = $shell.Color; Status = $shell.Status
        BackgroundType = $kind; Screens = $screens
    }
}

function Assert-Static($state) {
    if (($null -ne $state.BackgroundType -and $state.BackgroundType -ne 0) -or ($state.Status -band 6)) {
        throw 'This profile is not using a static desktop picture. Its current background was left intact.'
    }
    foreach ($screen in $state.Screens) {
        if (!$screen.File) { throw 'An attached monitor has no static picture.' }
    }
}

function Get-Picture([string] $path) {
    $file = Get-Item -LiteralPath $path
    if ($file.PSIsContainer) { throw "Expected an image file: $path" }
    $photo = [Drawing.Image]::FromFile($file.FullName)
    try {
        if ($photo.Width -lt 1 -or $photo.Height -lt 1) { throw "Invalid image: $path" }
        $format = $photo.RawFormat.Guid
        foreach ($ext in @('Jpeg','Png','Bmp','Gif','Tiff')) {
            if ($format -eq [Drawing.Imaging.ImageFormat]::$ext.Guid) {
                if ($ext -eq 'Jpeg') { return 'jpg' }
                return $ext.ToLowerInvariant()
            }
        }
        throw "Unsupported desktop picture format: $path"
    } finally { $photo.Dispose() }
}

function Save-Desktop($state) {
    if (Test-Path -LiteralPath $manifest -PathType Leaf) { return }
    if (Test-Path -LiteralPath $previous) { throw "Incomplete backup directory: $previous" }
    $stage = Join-Path $scratch ('previous-' + [Guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($stage)
    $records = @()
    foreach ($screen in $state.Screens) {
        $source = $screen.File
        if (!(Test-Path -LiteralPath $source -PathType Leaf)) {
            if ($state.Screens.Count -ne 1) { throw "Cannot save the original image for $($screen.Id)." }
            $source = Join-Path $env:APPDATA 'Microsoft\Windows\Themes\TranscodedWallpaper'
        }
        $ext = Get-Picture $source
        $name = 'monitor-{0:00}.{1}' -f ($records.Count+1),$ext
        $copy = Join-Path $stage $name
        [IO.File]::Copy($source,$copy)
        $sum = Get-ImageHash $copy
        if ($sum -ne (Get-ImageHash $source)) { throw 'The original image changed during backup.' }
        $records += [ordered]@{
            Id = $screen.Id; X = $screen.X; Y = $screen.Y; Width = $screen.Width; Height = $screen.Height
            Original = $screen.File; Copy = $name; SHA256 = $sum
        }
    }
    $info = [ordered]@{
        Version = 1; Saved = [DateTimeOffset]::Now.ToString('o'); UserSid = $sid
        BackgroundType = $state.BackgroundType; Status = $state.Status; BackgroundColor = $state.BackgroundColor
        Position = $state.Position; Screens = $records
    }
    [IO.File]::WriteAllText((Join-Path $stage 'desktop.json'),($info | ConvertTo-Json -Depth 6),[Text.UTF8Encoding]::new($false))
    [IO.Directory]::Move($stage,$previous)
}

function Read-Backup {
    $backup = Get-Content -Raw -Encoding UTF8 -LiteralPath $manifest | ConvertFrom-Json
    if ($backup.Version -ne 1 -or $backup.UserSid -ne $sid -or !$backup.Screens -or $backup.Position -notin (0..5)) {
        throw 'The backup is incomplete or belongs to a different Windows profile.'
    }
    foreach ($item in $backup.Screens) {
        if ($item.Copy -notmatch '^monitor-[0-9]+\.(jpg|png|bmp|gif|tiff)$' -or !$item.Id -or !$item.Original) { throw 'Invalid backup record.' }
        $copy = Join-Path $previous $item.Copy
        if (!(Test-Path -LiteralPath $copy -PathType Leaf) -or (Get-ImageHash $copy) -ne $item.SHA256) {
            throw "Backup check failed for $($item.Copy)."
        }
    }
    return $backup
}

function Set-Pictures($state, $targets, [int]$position) {
    try {
        if ($shell.Position -ne $position) { $shell.Position = $position }
        foreach ($screen in $state.Screens) {
            $path = $targets[$screen.Id]
            if ($screen.File -ne $path) { $shell.Set($screen.Id,$path) }
        }
        $actual = Get-DesktopState
        foreach ($screen in $actual.Screens) {
            if ($screen.File -ne $targets[$screen.Id]) { throw 'The Shell did not confirm the requested image.' }
        }
        if ($actual.Screens.Count -ne $state.Screens.Count -or $actual.Position -ne $position) { throw 'Monitor layout or position changed during the operation.' }
        $actual
    } catch {
        $reason = $_
        foreach ($screen in $state.Screens) {
            try { $shell.Set($screen.Id,$undo[$screen.Id]) }
            catch { Write-Warning "Could not restore the previous picture on $($screen.Id): $_" }
        }
        try { if ($shell.Position -ne $state.Position) { $shell.Position = $state.Position } }
        catch { Write-Warning "Could not restore the previous wallpaper position: $_" }
        throw $reason
    }
}

$mutex = [Threading.Mutex]::new($false,('Local\Sorvelune.StaticWallpaper.' + $sid))
$locked = $false
$oldTemp,$oldTmp = $env:TEMP,$env:TMP
$shell = $null
try {
    try { $locked = $mutex.WaitOne(10000) } catch [Threading.AbandonedMutexException] { $locked = $true }
    if (!$locked) { throw 'Another desktop wallpaper operation is running.' }
    $env:TEMP = $scratch
    $env:TMP = $scratch
    Add-Type -AssemblyName System.Drawing
    if (!('Sorvelune.Desktop.Wallpaper' -as [type])) { Add-Type -Path (Join-Path $PSScriptRoot 'DesktopWallpaper.cs') }
    $shell = [Sorvelune.Desktop.Wallpaper]::new()
    $state = Get-DesktopState
    if ($Action -eq 'Status') { $state | ConvertTo-Json -Depth 5; return }
    Assert-Static $state
    if ($Action -eq 'Apply') {
        if (!$Image) { $Image = Join-Path $PSScriptRoot 'desktop-wallpaper.png' }
        $picture = (Get-Item -LiteralPath $Image).FullName
        [void](Get-Picture $picture)
    }
    if ($Action -ne 'Restore') { Save-Desktop $state }
    $backup = Read-Backup
    if ($Action -eq 'Backup') { Write-Output $manifest; return }
    $targets = @{}
    $undo = @{}
    foreach ($screen in $state.Screens) {
        $record = @($backup.Screens | Where-Object { $_.Id -eq $screen.Id })
        if ($record.Count -eq 0 -and $state.Screens.Count -eq 1 -and $backup.Screens.Count -eq 1) {
            $record = @($backup.Screens[0])
        }
        if ($record.Count -ne 1) { throw 'The backup does not cover every attached monitor.' }
        $item = $record[0]
        $saved = Join-Path $previous $item.Copy
        $original = $saved
        if ((Test-Path -LiteralPath $item.Original -PathType Leaf) -and (Get-ImageHash $item.Original) -eq $item.SHA256) { $original = $item.Original }
        if (Test-Path -LiteralPath $screen.File -PathType Leaf) { $undo[$screen.Id] = $screen.File }
        elseif ($screen.File -eq $item.Original) { $undo[$screen.Id] = $saved }
        else { throw 'Cannot preserve the current wallpaper if a rollback is required.' }
        $targets[$screen.Id] = if ($Action -eq 'Apply') { $picture } else { $original }
    }
    $position = if ($Action -eq 'Apply') { 4 } else { $backup.Position }
    Set-Pictures $state $targets $position | ConvertTo-Json -Depth 5
} finally {
    if ($shell) { $shell.Dispose() }
    $env:TEMP,$env:TMP = $oldTemp,$oldTmp
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
