[CmdletBinding()]
param([Parameter(Mandatory)][string]$Archive)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$work = Join-Path $root '.build\universal'
$scratch = Join-Path $work 'tmp'
[void][IO.Directory]::CreateDirectory($scratch)
$stage = Join-Path $work ('kit-' + [Guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($stage)
$env:TEMP = $env:TMP = $scratch
$env:DOTNET_CLI_HOME = Join-Path $work 'dotnet'
$env:NUGET_PACKAGES = Join-Path $root '.build\windows\packages'
$env:DOTNET_CLI_TELEMETRY_OPTOUT = '1'
$env:DOTNET_GENERATE_ASPNET_CERTIFICATE = 'false'
$env:DOTNET_NOLOGO = '1'

& (Join-Path $root 'scripts\prepare-intro.ps1')
& (Join-Path $root 'scripts\prepare-theme-card.ps1')
foreach ($name in 'Restore.cmd','Setup.ps1') {
    Copy-Item -LiteralPath (Join-Path $root "app\setup\$name") -Destination $stage
}
$payload = Join-Path $stage 'payload'
$shared = Join-Path $payload 'common'
$files = @(
    'desktop\desktop-wallpaper.png'
    'desktop\desktop.ps1'
    'desktop\DesktopWallpaper.cs'
    'desktop\shell\desktop-icons.ps1'
    'desktop\shell\ShellNotify.cs'
    'desktop\shell\sorvelune.ico'
    'desktop\shell\velvet-empty.ico'
    'desktop\shell\velvet-full.ico'
    'desktop\shell-colors\color-state.ps1'
    'desktop\shell-colors\ColorSignal.cs'
)
foreach ($entry in $files) {
    $to = Join-Path $shared $entry
    [void][IO.Directory]::CreateDirectory((Split-Path $to))
    $source = switch ($entry) {
        'desktop\desktop-wallpaper.png' { Join-Path $root 'design\art\desktop-wallpaper.png' }
        'desktop\shell\sorvelune.ico' { Join-Path $root 'design\art\sorvelune.ico' }
        default { Join-Path $root ('app\' + $entry) }
    }
    [IO.File]::Copy($source,$to)
}
$themes = Join-Path $stage 'themes'
[void][IO.Directory]::CreateDirectory($themes)
foreach ($name in 'theme-gallery.html','velvet-dark.txt','paper-light.txt') {
    Copy-Item -LiteralPath (Join-Path $root "design\codex\$name") -Destination $themes
}

Copy-Item -LiteralPath (Join-Path $root 'app\launcher\codex-appearance.ps1') -Destination $themes

$compiler = Join-Path $env:SystemRoot 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$helper = Join-Path $work 'Sorvelune Backdrop.exe'
$sources = @(Get-ChildItem -LiteralPath (Join-Path $root 'app\launcher\wallpaper') -Filter '*.cs' -File | ForEach-Object FullName)
& $compiler /nologo /optimize+ /platform:anycpu /target:winexe /r:System.Windows.Forms.dll /r:System.Drawing.dll "/out:$helper" $sources
if ($LASTEXITCODE) { throw 'Could not build the wallpaper helper.' }

$project = Join-Path $root 'app\launcher\Sorvelune.Launcher.csproj'
foreach ($rid in 'win-x64','win-arm64') {
    $output = Join-Path $payload $rid
    & dotnet publish $project -c Release -f net10.0-windows -r $rid --self-contained true -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true -p:EnableCompressionInSingleFile=true --artifacts-path (Join-Path $work 'obj') -o $output --source 'https://api.nuget.org/v3/index.json' --nologo --disable-build-servers
    if ($LASTEXITCODE) { throw "Launcher build failed for $rid." }
    Copy-Item -LiteralPath $helper -Destination $output
    $media = Join-Path $output 'wallpaper'
    [void][IO.Directory]::CreateDirectory($media)
    foreach ($name in 'chat-backdrop.jpg','main-scene.jpg') {
        Copy-Item -LiteralPath (Join-Path $root "design\art\$name") -Destination $media
    }
}
$notices = Join-Path $stage 'Licenses'
[void][IO.Directory]::CreateDirectory($notices)
Copy-Item -LiteralPath (Join-Path $root 'design\art\CREDITS.md') -Destination $notices
Copy-Item -LiteralPath (Join-Path $root 'LICENSE') -Destination (Join-Path $notices 'Sorvelune-MIT.txt')
$resolved = Join-Path $work 'obj\bin\Sorvelune.Launcher\release_win-x64\Sorvelune Launcher.deps.json'
$libraries = (Get-Content -Raw -LiteralPath $resolved | ConvertFrom-Json).libraries.PSObject.Properties.Name
foreach ($spec in @(
    @{Pattern='runtimepack.Microsoft.NETCore.App.Runtime.win-x64/*'; Names=@('LICENSE.TXT','THIRD-PARTY-NOTICES.TXT'); Label='NET'},
    @{Pattern='runtimepack.Microsoft.WindowsDesktop.App.Runtime.win-x64/*'; Names=@('LICENSE'); Label='WindowsDesktop'},
    @{Pattern='Microsoft.Web.WebView2/*'; Names=@('LICENSE.txt','NOTICE.txt'); Label='WebView2'}
)) {
    $library = $libraries -like $spec.Pattern | Select-Object -First 1
    if (!$library) { throw "Could not locate licensing for $($spec.Label)." }
    $package = Join-Path $env:NUGET_PACKAGES ($library.ToLowerInvariant().Replace('runtimepack.',''))
    foreach ($file in $spec.Names) { [IO.File]::Copy((Join-Path $package $file),(Join-Path $notices "$($spec.Label)-$file")) }
}
$zip = [IO.Path]::GetFullPath($Archive)
if ([IO.Path]::GetExtension($zip) -ne '.zip') { throw 'The output filename must end in .zip.' }
[void][IO.Directory]::CreateDirectory((Split-Path $zip))
Add-Type -AssemblyName System.IO.Compression.FileSystem
$temporaryZip = Join-Path (Split-Path $zip) ([Guid]::NewGuid().ToString('N') + '.zip')
[IO.Compression.ZipFile]::CreateFromDirectory($stage,$temporaryZip,[IO.Compression.CompressionLevel]::Optimal,$false)
if ([IO.File]::Exists($zip)) { [IO.File]::Replace($temporaryZip,$zip,[NullString]::Value) }
else { [IO.File]::Move($temporaryZip,$zip) }
Write-Output $stage
