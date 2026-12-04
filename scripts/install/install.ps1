[CmdletBinding()]
param(
    [Parameter(Mandatory,Position=0)][ValidateSet('Install','Restore','Reset','Verify')][string]$Action,
    [Parameter(Position=1)][ValidateSet('Windows','Codex','Both')][string]$Component = 'Both',
    [ValidateSet('Keep','Dark','Light')][string]$Apps,
    [ValidateSet('Dark','Light')][string]$Palette,
    [ValidatePattern('^[A-Za-z0-9-]+/[A-Za-z0-9_.-]+$')][string]$Repository
)

$ErrorActionPreference = 'Stop'
$root = Split-Path (Split-Path $PSScriptRoot)
$name = 'Sorvelune-Setup.exe'
$installer = Join-Path $root $name
$checksum = [IO.Path]::ChangeExtension($installer,'.sha256')

function Confirm-Installer([string]$file,[string]$manifest) {
    $line = [IO.File]::ReadAllText($manifest).Trim()
    if ($line -notmatch '^([a-fA-F0-9]{64})  Sorvelune-Setup\.exe$') { throw 'Invalid Sorvelune checksum file.' }
    $expected = $Matches[1]
    if ((Get-FileHash -Algorithm SHA256 -LiteralPath $file).Hash -ne $expected) { throw 'The installer SHA-256 does not match.' }
}

function Get-GitHubProject {
    if (Get-Command git -ErrorAction SilentlyContinue) {
        $origin = git -C $root config --get remote.origin.url
        if ($LASTEXITCODE -eq 0 -and $origin -match '^(?:https://github\.com/|git@github\.com:|ssh://git@github\.com/)([\w-]+/[\w.-]+?)(?:\.git)?/?$') { return $Matches[1] }
    }
    throw 'No GitHub origin. Supply -Repository OWNER/REPO or copy the release EXE and SHA-256 file into the project root.'
}

function Get-ReleaseAssets([string]$project,[string]$folder) {
    $hashName = [IO.Path]::ChangeExtension($name,'.sha256')
    try {
        $release = Invoke-RestMethod -Uri "https://api.github.com/repos/$project/releases/latest" -Headers @{'User-Agent'='Sorvelune-Setup';Accept='application/vnd.github+json'}
    } catch {
        if ([int]$_.Exception.Response.StatusCode -notin 401,403,404,429) { throw }
        # GitHub hides private repositories from anonymous requests.
        $gh = Get-Command gh.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if (!$gh) {
            throw 'The latest release is unavailable publicly. Install GitHub CLI and sign in, or place the release EXE and SHA-256 file in the project root.'
        }
        & $gh.Source release download --repo "github.com/$project" --pattern $name --pattern $hashName --dir $folder
        if ($LASTEXITCODE -ne 0) { throw "GitHub CLI could not download the release from $project. Check gh auth status and your repository access." }
        foreach ($file in $name,$hashName) {
            if (![IO.File]::Exists((Join-Path $folder $file))) { throw "Missing release asset: $file" }
        }
        return
    }

    $tag = [Uri]::EscapeDataString([string]$release.tag_name)
    if (!$tag -or $tag -in '.','..') { throw 'No published release tag.' }
    $assetNames = @($release.assets | ForEach-Object { $_.name })
    foreach ($file in $name,$hashName) {
        if ($file -cnotin $assetNames) { throw "Missing release asset: $file" }
    }
    $ProgressPreference = 'SilentlyContinue'
    foreach ($file in $hashName,$name) {
        Invoke-WebRequest -UseBasicParsing -Uri "https://github.com/$project/releases/download/$tag/$file" -OutFile (Join-Path $folder $file)
    }
}

$downloads = Join-Path $root '.build\download'
$stage = $null
try {
    if (($Apps -and $Component -eq 'Codex') -or ($Palette -and $Component -eq 'Windows') -or
        (($Palette -or $Apps) -and $Action -in 'Restore','Verify') -or
        ($Action -eq 'Verify' -and $PSBoundParameters.ContainsKey('Component'))) {
        throw 'These options do not apply to the selected component or operation.'
    }
    if (![IO.File]::Exists($installer)) {
        if (!$Repository) { $Repository = Get-GitHubProject }
        if ($Repository.Split('/')[1] -in '.','..') { throw 'Invalid GitHub repository.' }
        $stage = Join-Path $downloads ([Guid]::NewGuid().ToString('N'))
        [void][IO.Directory]::CreateDirectory($stage)
        Get-ReleaseAssets $Repository $stage
        $installer = Join-Path $stage $name
        $checksum = [IO.Path]::ChangeExtension($installer,'.sha256')
    }
    Confirm-Installer $installer $checksum
    $options = @('--verify-package')
    if ($Action -ne 'Verify') {
        $options = @(('--' + $Action.ToLowerInvariant()), $Component.ToLowerInvariant())
        if ($Apps) { $options += @('--apps', $Apps.ToLowerInvariant()) }
        if ($Palette) { $options += @('--palette', $Palette.ToLowerInvariant()) }
    }
    $started = [DateTime]::UtcNow
    $process = Start-Process -FilePath $installer -ArgumentList $options -Wait -PassThru -WindowStyle Hidden
    $code = $process.ExitCode
    $report = Join-Path $env:LOCALAPPDATA 'Sorvelune\setup-result.txt'
    if ($Action -ne 'Verify' -and [IO.File]::Exists($report) -and [IO.File]::GetLastWriteTimeUtc($report) -ge $started) {
        Write-Output ([IO.File]::ReadAllText($report).Trim())
    }
    if ($code -ne 0) { [Console]::Error.WriteLine("Sorvelune returned $code.") }
    elseif ($Action -eq 'Verify') { Write-Output 'Installer SHA-256 and package verification passed.' }
    exit $code
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 1
} finally {
    if ($stage -and [IO.Directory]::Exists($stage)) {
        foreach ($file in 'Sorvelune-Setup.exe','Sorvelune-Setup.sha256') { [IO.File]::Delete((Join-Path $stage $file)) }
        [IO.Directory]::Delete($stage)
    }
}
