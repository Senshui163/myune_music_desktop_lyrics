[CmdletBinding()]
param(
    [ValidateSet('Prepare','Player')]
    [string]$Target = 'Player',
    [string]$Upstream = 'https://github.com/xiaobaimc/myune_music.git',
    [string]$BuildRoot = (Join-Path $PSScriptRoot 'build')
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$BuildRoot = [IO.Path]::GetFullPath($BuildRoot)
$playerRoot = Join-Path $BuildRoot 'myune_music'
$sources = Join-Path $PSScriptRoot 'player'
$commit = '267c611ea44f7efff7b692a77b82f9a8f9d83867'
$patch = Join-Path $sources 'integration.patch'

function Invoke-Checked {
    param([string]$Command, [string[]]$Arguments)
    & $Command @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Command failed ($LASTEXITCODE)." }
}

function Initialize-MyuneSource {
    $newTree = -not (Test-Path -LiteralPath $playerRoot)
    if ($newTree) {
        Invoke-Checked git @('init','--quiet',$playerRoot)
        Invoke-Checked git @('-C',$playerRoot,'fetch','--depth=1','--no-tags',$Upstream,'refs/tags/v0.9.8')
        $ref = 'FETCH_HEAD'
    } else {
        if (-not (Test-Path -LiteralPath "$playerRoot\.git" -PathType Container)) {
            throw 'Destination is not a prepared source tree. Choose a new -BuildRoot.'
        }
        $ref = 'HEAD'
    }
    $revision = & git -C $playerRoot rev-parse --verify "$ref^{commit}"
    if ($LASTEXITCODE -ne 0 -or $revision -ne $commit) {
        throw 'Expected Myune v0.9.8. Check the upstream or choose a new -BuildRoot.'
    }
    if ($newTree) {
        Invoke-Checked git @('-C',$playerRoot,'config','core.autocrlf','false')
        Invoke-Checked git @('-C',$playerRoot,'checkout','--quiet','--detach',$commit)
        Invoke-Checked git @('-C',$playerRoot,'apply','--check',$patch)
        Invoke-Checked git @('-C',$playerRoot,'apply',$patch)
    } else {
        Invoke-Checked git @('-C',$playerRoot,'apply','--reverse','--check',$patch)
    }
    foreach ($relative in @('lib/window/desktop_lyrics.dart', 'test/desktop_lyrics_test.dart',
            'windows/lyrics/CMakeLists.txt', 'windows/lyrics/MyuneLyrics.cs')) {
        $from = Join-Path $sources $relative
        $to = Join-Path $playerRoot $relative
        if (Test-Path -LiteralPath $to) {
            if ((Get-FileHash -LiteralPath $to).Hash -ne (Get-FileHash -LiteralPath $from).Hash) {
                throw "Source differs at $relative. Preserve your edits and choose a new -BuildRoot."
            }
        } else {
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to))
            Copy-Item -LiteralPath $from -Destination $to
        }
    }
    Write-Host "Prepared $playerRoot"
}

[void][IO.Directory]::CreateDirectory($BuildRoot)
Initialize-MyuneSource
if ($Target -eq 'Player') {
    Push-Location -LiteralPath $playerRoot
    try {
        Invoke-Checked flutter @('pub','get','--enforce-lockfile')
        Invoke-Checked flutter @('test','--no-pub','test/desktop_lyrics_test.dart')
        Invoke-Checked flutter @('build','windows','--release','--no-pub')
        $release = Join-Path $playerRoot 'build\windows\x64\runner\Release'
        foreach ($file in 'myune_music.exe','MyuneLyrics.exe','data\app.so') {
            if (-not (Test-Path -LiteralPath (Join-Path $release $file))) {
                throw "Missing $file in $release"
            }
        }
        Copy-Item -LiteralPath "$playerRoot\LICENSE" -Destination "$release\LICENSE.txt"
        Write-Host "Built $release"
    } finally {
        Pop-Location
    }
}
