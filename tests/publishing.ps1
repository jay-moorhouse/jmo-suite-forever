# Exercise the real publisher with a local HTTP mock. No external upload is performed.
$ErrorActionPreference = 'Stop'
$suiteRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$publisherTestToc = Get-Content -LiteralPath (Join-Path $suiteRoot 'JmoSuite.toc')
$publisherTestVersion = (($publisherTestToc | Where-Object { $_ -match '^## Version: ' }) -split ': ', 2)[1]
$publisherTestInterface = [int]((($publisherTestToc | Where-Object { $_ -match '^## Interface: ' }) -split ': ', 2)[1])
$publisherTestGameVersion = '{0}.{1}.{2}' -f [Math]::Floor($publisherTestInterface / 10000), [Math]::Floor(($publisherTestInterface % 10000) / 100), ($publisherTestInterface % 100)
$publishTestState = @{getRequests = 0; postRequests = 0; publishedVersions = $null}
function Invoke-RestMethod {
    param($Method, $Uri, $Headers, $Form)
    if ($Headers['X-Api-Token'] -ne 'test-token-not-real') { throw 'Unexpected authentication header.' }
    if ($Method -eq 'Post') {
        if ($Uri -ne 'https://wow.curseforge.com/api/projects/12345/upload-file') { throw 'Wrong project destination.' }
        $metadata = $Form.metadata | ConvertFrom-Json
        if ($metadata.displayName -ne "Jmo Suite $publisherTestVersion" -or $metadata.releaseType -ne 'release') { throw 'Wrong release metadata.' }
        if (-not $metadata.changelog.Contains("Jmo Suite $publisherTestVersion")) { throw 'Changelog missing.' }
        if ($Form.file.Name -ne "JmoSuite-$publisherTestVersion.zip") { throw 'Uploaded wrong artifact.' }
        $publishTestState.publishedVersions = @($metadata.gameVersions)
        $publishTestState.postRequests++
        return @{id = 98765}
    }
    if ($Uri -ne 'https://wow.curseforge.com/api/game/versions') { throw 'Unexpected lookup.' }
    $publishTestState.getRequests++
    return @(@{id = 12; name = 'unrelated-version'}, @{id = 345; name = $publisherTestGameVersion})
}
$previousToken = $env:CURSEFORGE_API_TOKEN
try {
    $env:CURSEFORGE_API_TOKEN = 'test-token-not-real'
    & (Join-Path $suiteRoot 'release/Publish-CurseForge.ps1') -ProjectId 12345
    if ($publishTestState.getRequests -ne 1 -or $publishTestState.postRequests -ne 1 -or $publishTestState.publishedVersions[0] -ne 345) { throw 'Automatic game version lookup failed.' }
    & (Join-Path $suiteRoot 'release/Publish-CurseForge.ps1') -ProjectId 12345 -GameVersionIds @(678)
    if ($publishTestState.getRequests -ne 1 -or $publishTestState.postRequests -ne 2 -or $publishTestState.publishedVersions[0] -ne 678) { throw 'Explicit version override failed.' }
    $env:CURSEFORGE_API_TOKEN = ''
    $rejected = $false
    try { & (Join-Path $suiteRoot 'release/Publish-CurseForge.ps1') -ProjectId 12345 }
    catch { $rejected = $_.Exception.Message -like '*CURSEFORGE_API_TOKEN*' }
    if (-not $rejected -or $publishTestState.postRequests -ne 2) { throw 'Missing credentials did not prevent upload.' }
    Write-Output 'PASS: publishing metadata, game-version resolution/override, exact ZIP selection and missing-token guard (HTTP mocked; no upload performed).'
} finally { $env:CURSEFORGE_API_TOKEN = $previousToken }
