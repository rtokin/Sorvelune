[CmdletBinding()]
param([string]$Output, [string]$Payload)

$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot
if (!$Output) { $Output = Join-Path $project 'Sorvelune-Setup.exe' }
$work = Join-Path $project '.build\setup-exe'
[void][IO.Directory]::CreateDirectory($work)
$oldTemp,$oldTmp,$oldPreference = $env:TEMP,$env:TMP,$ProgressPreference
try {
    $env:TEMP = $env:TMP = $work
    $ProgressPreference = 'SilentlyContinue'
    if (!$Payload) {
        $Payload = Join-Path $work 'payload.zip'
        & (Join-Path $project 'scripts\build-kit.ps1') -Archive $Payload
    }

    $boot = Join-Path $work 'MicrosoftEdgeWebview2Setup.exe'
    if (![IO.File]::Exists($boot)) {
        Invoke-WebRequest -UseBasicParsing -Uri 'https://go.microsoft.com/fwlink/p/?LinkId=2124703' -OutFile $boot
    }
    $signature = Get-AuthenticodeSignature -FilePath $boot
    if ($signature.Status -ne 'Valid' -or !$signature.SignerCertificate -or
        $signature.SignerCertificate.GetNameInfo('SimpleName',$false) -ne 'Microsoft Corporation') {
        throw 'The WebView2 bootstrapper does not have a valid Microsoft signature.'
    }
    $compiler = Join-Path $env:SystemRoot 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
    $sources = @(Get-ChildItem -LiteralPath (Join-Path $project 'app\setup\gui') -Filter '*.cs' -File | ForEach-Object FullName)
    $icon = Join-Path $project 'design\art\sorvelune.ico'
    $manifest = Join-Path $project 'app\setup\gui\Setup.manifest'
    $hero = Join-Path $project 'design\art\chat-backdrop.jpg'
    $target = [IO.Path]::GetFullPath($Output)
    [void][IO.Directory]::CreateDirectory((Split-Path $target))
    $staged = Join-Path $work ('SorveluneSetup-' + [Guid]::NewGuid().ToString('N') + '.exe')
    $flags = @('/nologo','/optimize+','/platform:anycpu','/target:winexe','/codepage:65001',
        "/out:$staged","/win32icon:$icon","/win32manifest:$manifest",'/r:System.dll','/r:System.Core.dll','/r:System.Drawing.dll',
        '/r:System.Windows.Forms.dll','/r:System.IO.Compression.dll',
        "/resource:$Payload,Sorvelune.Payload","/resource:$boot,Sorvelune.WebView2","/resource:$hero,Sorvelune.Hero")
    & $compiler $flags $sources
    if ($LASTEXITCODE) { throw 'Could not build the installer.' }
    if ([IO.File]::Exists($target)) { [IO.File]::Replace($staged,$target,[NullString]::Value) }
    else { [IO.File]::Move($staged,$target) }
    $hash = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash.ToLowerInvariant()
    $hashFile = [IO.Path]::ChangeExtension($target, '.sha256')
    [IO.File]::WriteAllText($hashFile, $hash + '  ' + [IO.Path]::GetFileName($target) + [Environment]::NewLine, [Text.Encoding]::ASCII)
    Write-Output $target
} finally {
    $env:TEMP,$env:TMP,$ProgressPreference = $oldTemp,$oldTmp,$oldPreference
}
