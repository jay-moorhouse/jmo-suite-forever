# Build locally: ./release/Build-Release.ps1
# Upload a release: ./release/Build-Release.ps1 -Upload -ProjectId 12345 -GameVersionIds 67890
# Upload credentials are read only from CURSEFORGE_API_TOKEN, never stored in the addon/ZIP.
param(
    [string]$OutputDirectory,
    [switch]$Upload,
    [int]$ProjectId,
    [int[]]$GameVersionIds
)
$ErrorActionPreference = 'Stop'
$suiteRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$tocPath = Join-Path $suiteRoot 'JmoSuite.toc'
$toc = Get-Content -LiteralPath $tocPath
$versionLine = @($toc | Where-Object { $_ -match '^## Version: (\d+\.\d+\.\d+)$' })
if ($versionLine.Count -ne 1) { throw 'The TOC must contain one numeric major.minor.patch version.' }
$currentVersion = ($versionLine[0] -split ': ', 2)[1]
foreach ($requiredDocument in @('LICENSE.txt','README.txt','NOTICE.txt')) {
    if (-not (Test-Path -LiteralPath (Join-Path $suiteRoot $requiredDocument) -PathType Leaf)) { throw "Missing release document: $requiredDocument" }
}
$notes = @(Get-Content -LiteralPath (Join-Path $PSScriptRoot 'notes.json') -Raw | ConvertFrom-Json)
if ($notes.Count -eq 0 -or $notes[0].version -ne $currentVersion) { throw 'The newest notes.json entry must match the TOC version.' }
$previousVersion = $null
foreach ($entry in $notes) {
    if ($entry.version -notmatch '^\d+\.\d+\.\d+$' -or @($entry.changes).Count -eq 0) { throw 'Each release needs a numeric version and at least one change.' }
    $parsedVersion = [Version]$entry.version
    if ($previousVersion -and $parsedVersion -ge $previousVersion) { throw 'Release notes must have unique versions, newest first.' }
    $previousVersion = $parsedVersion
    foreach ($change in $entry.changes) { if ([string]::IsNullOrWhiteSpace($change)) { throw 'Empty release note.' } }
}
function Lua-String([string]$Value) {
    return '"' + $Value.Replace('\', '\\').Replace('"', '\"').Replace("`r", '\r').Replace("`n", '\n').Replace("`t", '\t') + '"'
}
$lua = @('-- Generated from release/notes.json by release/Build-Release.ps1.', 'local _, Suite = ...', 'Suite.ReleaseNotes = {')
foreach ($entry in $notes) {
    $lua += '    {version = ' + (Lua-String $entry.version) + ', changes = {'
    foreach ($change in $entry.changes) { $lua += '        ' + (Lua-String $change) + ',' }
    $lua += '    }},'
}
$lua += '}'
[IO.File]::WriteAllLines((Join-Path $suiteRoot 'ReleaseNotes.lua'), $lua, (New-Object Text.UTF8Encoding($false)))
$changelog = 'Jmo Suite ' + $currentVersion + "`n`n" + (($notes[0].changes | ForEach-Object { '- ' + $_ }) -join "`n")
[IO.File]::WriteAllText((Join-Path $suiteRoot 'CHANGELOG.txt'), $changelog)
# Refuse a package with missing runtime files listed in its TOC.
foreach ($line in $toc) {
    if ($line.Trim() -and -not $line.Trim().StartsWith('#')) {
        if (-not (Test-Path -LiteralPath (Join-Path $suiteRoot $line.Trim()) -PathType Leaf)) { throw "Missing TOC file: $line" }
    }
}
if (-not $OutputDirectory) { $OutputDirectory = Join-Path $suiteRoot 'dist' }
$OutputDirectory = [IO.Path]::GetFullPath($OutputDirectory)
New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
$zipPath = Join-Path $OutputDirectory "JmoSuite-$currentVersion.zip"
Add-Type -AssemblyName System.IO.Compression
$stream = [IO.File]::Open($zipPath, [IO.FileMode]::Create)
$archive = [IO.Compression.ZipArchive]::new($stream, [IO.Compression.ZipArchiveMode]::Create)
try {
    # Only runtime files. No development scripts, tests, account settings or credentials.
    foreach ($file in (Get-ChildItem -LiteralPath $suiteRoot -File | Where-Object {
        $_.Extension -in @('.lua','.toc','.xml','.tga','.blp','.ogg','.mp3','.wav') -or
        $_.Name -in @('LICENSE.txt','README.txt','NOTICE.txt','CHANGELOG.txt')
    })) {
        $zipEntry = $archive.CreateEntry('JmoSuite/' + $file.Name, [IO.Compression.CompressionLevel]::Optimal)
        $inputStream = [IO.File]::OpenRead($file.FullName)
        $outputStream = $zipEntry.Open()
        try { $inputStream.CopyTo($outputStream) }
        finally { $inputStream.Dispose(); $outputStream.Dispose() }
    }
} finally { $archive.Dispose(); $stream.Dispose() }
[IO.File]::WriteAllText((Join-Path $OutputDirectory "JmoSuite-$currentVersion-changelog.txt"), $changelog)
Write-Output "Created $zipPath"
if ($Upload) {
    & (Join-Path $PSScriptRoot 'Publish-CurseForge.ps1') -ProjectId $ProjectId -GameVersionIds $GameVersionIds
}
