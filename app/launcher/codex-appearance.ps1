[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('Apply','Restore')][string]$Action,
    [Alias('Mode')][ValidateSet('Dark','Light','System')][string]$Palette = 'Dark'
)

$ErrorActionPreference = 'Stop'
$backup = Join-Path $PSScriptRoot 'appearance-before.json'
if ($Action -eq 'Restore' -and ![IO.File]::Exists($backup)) { return }

$package = Get-AppxPackage -Name OpenAI.Codex -ErrorAction SilentlyContinue |
    Where-Object PackageFamilyName -eq 'OpenAI.Codex_2p2nqsd0c76g0' |
    Select-Object -First 1
$cli = if ($package) { Join-Path $package.InstallLocation 'app\resources\codex.exe' }
if (!$cli -or ![IO.File]::Exists($cli)) {
    if ($Action -eq 'Restore') { throw 'Install Codex for Windows again to restore its saved appearance.' }
    Write-Output 'SORVELUNE_MANUAL_THEME'
    return
}

function Read-Palette([string]$name, [string]$variant) {
    $encoded = [IO.File]::ReadAllText((Join-Path $PSScriptRoot $name)).Trim()
    $prefix = 'codex-theme-v1:'
    if (!$encoded.StartsWith($prefix, [StringComparison]::Ordinal)) { throw "Invalid theme file: $name" }
    $theme = ConvertFrom-Json $encoded.Substring($prefix.Length)
    if ($theme.variant -cne $variant -or !$theme.codeThemeId -or !$theme.theme.fonts) {
        throw "Invalid $variant theme: $name"
    }
    return $theme
}

function Send-Request([int]$id, [string]$method, $parameters) {
    $message = @{id=$id; method=$method; params=$parameters} | ConvertTo-Json -Depth 32 -Compress
    $writer.WriteLine($message)
    $deadline = [DateTime]::UtcNow.AddSeconds(25)
    while ($true) {
        $remaining = ($deadline - [DateTime]::UtcNow).TotalMilliseconds
        if ($remaining -le 0) { throw "Codex timed out during $method." }
        $line = $server.StandardOutput.ReadLineAsync()
        if (!$line.Wait([int]$remaining)) { throw "Codex timed out during $method." }
        if ($null -eq $line.Result) { throw "Codex closed the connection during $method." }
        # A config response can also contain unrelated private settings. Keep it in memory.
        try { $reply = ConvertFrom-Json -InputObject $line.Result -ErrorAction Stop }
        catch { throw "Codex returned an unreadable response to $method." }
        if ($reply.id -ne $id) { continue }
        if ($null -ne $reply.error) {
            $failure = [InvalidOperationException]::new("Codex rejected $method (code $($reply.error.code)).")
            $failure.Data['rpcCode'] = $reply.error.code
            throw $failure
        }
        return $reply.result
    }
}

if ($Action -eq 'Apply') {
    $dark = Read-Palette 'velvet-dark.txt' 'dark'
    $light = Read-Palette 'paper-light.txt' 'light'
}
$themeValues = [ordered]@{
    appearanceTheme = $Palette.ToLowerInvariant()
    appearanceDarkCodeThemeId = $dark.codeThemeId
    appearanceDarkChromeTheme = $dark.theme
    appearanceLightCodeThemeId = $light.codeThemeId
    appearanceLightChromeTheme = $light.theme
}
$utf8 = [Text.UTF8Encoding]::new($false)
$start = [Diagnostics.ProcessStartInfo]::new($cli, 'app-server')
$start.WorkingDirectory = $PSScriptRoot
$start.UseShellExecute = $false
$start.CreateNoWindow = $true
$start.RedirectStandardInput = $true
$start.RedirectStandardOutput = $true
$start.RedirectStandardError = $true
$start.StandardOutputEncoding = $utf8
$server = [Diagnostics.Process]::new()
$server.StartInfo = $start
$started = $false
$writer = $null
try {
    try {
        $started = $server.Start()
        $server.BeginErrorReadLine()
        $writer = [IO.StreamWriter]::new($server.StandardInput.BaseStream, $utf8, 1024, $true)
        $writer.AutoFlush = $true
        $handshake = Send-Request 1 'initialize' @{clientInfo=@{name='sorvelune'; version='1'}}
        $writer.WriteLine('{"method":"initialized","params":{}}')
        $layers = (Send-Request 2 'config/read' @{includeLayers=$true}).layers
        $layer = @($layers | Where-Object { $_.name.type -eq 'user' -and !$_.name.profile })
        if ($layer.Count -ne 1 -or !$layer[0].version) { throw 'No writable Codex user configuration.' }
        $user = $layer[0]
        $file = [IO.Path]::GetFullPath($user.name.file)
        if ($file -ine [IO.Path]::GetFullPath((Join-Path $handshake.codexHome 'config.toml'))) {
            throw 'Unexpected Codex configuration path.'
        }
    } catch {
        if ($Action -eq 'Restore') { throw }
        Write-Output 'SORVELUNE_MANUAL_THEME'
        return
    }

    $exists = [IO.File]::Exists($backup)
    if ($exists) {
        $snapshot = [IO.File]::ReadAllText($backup) | ConvertFrom-Json
        $names = @($snapshot.values.PSObject.Properties.Name)
        if ($snapshot.version -ne 1 -or $snapshot.file -ine $file -or
            $names.Count -ne $themeValues.Count -or @($themeValues.Keys | Where-Object { $_ -cnotin $names }).Count) {
            throw 'The saved appearance belongs to a different Codex profile or the snapshot is incomplete.'
        }
    } else {
        $previous = [ordered]@{}
        foreach ($key in $themeValues.Keys) { $previous[$key] = $user.config.desktop.$key }
        $record = @{version=1; file=$file; values=$previous} | ConvertTo-Json -Depth 32
        $pending = "$backup.$([Guid]::NewGuid().ToString('N')).tmp"
        try {
            [IO.File]::WriteAllText($pending, $record, $utf8)
            [IO.File]::Move($pending, $backup)
        } finally { [IO.File]::Delete($pending) }
    }

    $edits = foreach ($key in $themeValues.Keys) {
        $value = if ($Action -eq 'Apply') { $themeValues[$key] } else { $snapshot.values.$key }
        @{keyPath="desktop.$key"; value=$value; mergeStrategy='replace'}
    }
    # The version check protects edits to config.toml made while setup was open.
    try {
        $written = Send-Request 3 'config/batchWrite' @{edits=@($edits); expectedVersion=$user.version; filePath=$file}
    } catch {
        # An explicit rejection means nothing was written, including on a version conflict.
        if (!$exists -and $_.Exception.Data.Contains('rpcCode')) { [IO.File]::Delete($backup) }
        if ($Action -eq 'Apply' -and $_.Exception.Data['rpcCode'] -eq -32601) {
            Write-Output 'SORVELUNE_MANUAL_THEME'
            return
        }
        throw
    }
    if ($written.status -notin 'ok','okOverridden') { throw 'Codex did not confirm the appearance change.' }
    if ($Action -eq 'Restore') { [IO.File]::Delete($backup) }
    if ($written.status -eq 'okOverridden' -and $Action -eq 'Apply') { Write-Output 'SORVELUNE_MANUAL_THEME' }
} finally {
    if ($started) {
        try { if ($writer) { $writer.Dispose() } } catch [IO.IOException] {}
        try { $server.StandardInput.Close() } catch [IO.IOException] {}
        if (!$server.WaitForExit(2000)) { try { $server.Kill() } catch [InvalidOperationException] {} }
    }
    $server.Dispose()
}
