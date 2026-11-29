$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot
$images = [ordered]@{}
foreach ($entry in @{ throne = 'main-scene.jpg'; ink = 'opening-ink.jpg' }.GetEnumerator()) {
    $path = Join-Path $project ('design\art\' + $entry.Value)
    $bytes = [IO.File]::ReadAllBytes($path)
    if ($bytes.Length -gt 32MB -or $bytes.Length -lt 4 -or $bytes[0] -ne 255 -or $bytes[1] -ne 216) {
        throw "Expected a JPEG of up to 32 MB: $path"
    }
    $images[$entry.Key] = 'data:image/jpeg;base64,' + [Convert]::ToBase64String($bytes)
}
$script = 'window.sorveluneImages = ' + (ConvertTo-Json $images -Compress) + ';'
$target = Join-Path $project 'design\intro\media\images.js'
[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target)) | Out-Null
[IO.File]::WriteAllText($target, $script, [Text.UTF8Encoding]::new($false))
