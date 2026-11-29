$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot
$folder = Join-Path $project 'design\codex'
$encoding = [Text.UTF8Encoding]::new($false)
$sets = foreach ($filename in @('velvet-dark.txt', 'paper-light.txt')) {
    $line = [IO.File]::ReadAllText((Join-Path $folder $filename)).Trim()
    $prefix = 'codex-theme-v1:'
    if (!$line.StartsWith($prefix, [StringComparison]::Ordinal)) { throw "Invalid theme: $filename" }
    [ordered]@{ code = $line; value = ($line.Substring($prefix.Length) | ConvertFrom-Json) }
}
$page = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'theme-card.template.html'))
$data = (ConvertTo-Json -InputObject @($sets) -Depth 10 -Compress).Replace('<', '\u003c')
$page = $page.Replace('__PALETTES__', $data)
$art = Join-Path $project 'design\art\chat-backdrop.jpg'
if (!(Test-Path -LiteralPath $art -PathType Leaf)) { $art = Join-Path $project 'design\art\main-scene.jpg' }
$page = $page.Replace('__ART__', [Convert]::ToBase64String([IO.File]::ReadAllBytes($art)))
foreach ($face in @('Roman','Italic')) {
    $path = Join-Path $project "design\intro\fonts\Cormorant-$face.ttf"
    $page = $page.Replace("__FONT_${face}__", [Convert]::ToBase64String([IO.File]::ReadAllBytes($path)))
}
$license = [IO.File]::ReadAllText((Join-Path $project 'design\intro\fonts\OFL.txt')).Replace('--','- -')
$page = $page.Replace('__FONT_LICENSE__',$license)
[IO.File]::WriteAllText((Join-Path $folder 'theme-gallery.html'), $page, $encoding)
