# Upload an existing, tested ZIP. This script never rebuilds it after verification.
param([Parameter(Mandatory)][int]$ProjectId, [int[]]$GameVersionIds)
$ErrorActionPreference = 'Stop'
if ($ProjectId -le 0) { throw 'A valid CurseForge project ID is required.' }
if (-not $env:CURSEFORGE_API_TOKEN) { throw 'Configure CURSEFORGE_API_TOKEN in the publishing environment.' }
$suiteRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$toc = Get-Content -LiteralPath (Join-Path $suiteRoot 'JmoSuite.toc')
$version = (($toc | Where-Object { $_ -match '^## Version: ' }) -split ': ', 2)[1]
$zipPath = Join-Path $suiteRoot "dist/JmoSuite-$version.zip"
& (Join-Path $PSScriptRoot 'Test-Package.ps1') -ZipPath $zipPath
$headers = @{'X-Api-Token' = $env:CURSEFORGE_API_TOKEN}
if (-not $GameVersionIds) {
    $interfaceLine = @($toc | Where-Object { $_ -match '^## Interface: \d+$' })
    if ($interfaceLine.Count -ne 1) { throw 'Provide GameVersionIds for a multi-interface addon.' }
    $interfaceNumber = [int](($interfaceLine[0] -split ': ', 2)[1])
    $gameVersionName = '{0}.{1}.{2}' -f [Math]::Floor($interfaceNumber / 10000), [Math]::Floor(($interfaceNumber % 10000) / 100), ($interfaceNumber % 100)
    $supported = Invoke-RestMethod -Uri 'https://wow.curseforge.com/api/game/versions' -Headers $headers
    $matches = @($supported | Where-Object { $_.name -eq $gameVersionName })
    if ($matches.Count -ne 1) { throw "Cannot uniquely resolve CurseForge version $gameVersionName. Set CF_GAME_VERSION_IDS or pass GameVersionIds explicitly." }
    $GameVersionIds = @([int]$matches[0].id)
}
if (@($GameVersionIds | Where-Object { $_ -le 0 }).Count) { throw 'Invalid CurseForge game-version IDs.' }
$changelog = Get-Content -LiteralPath (Join-Path $suiteRoot 'CHANGELOG.txt') -Raw
$metadata = @{displayName = "Jmo Suite $version"; changelog = $changelog; changelogType = 'text';
    releaseType = 'release'; gameVersions = @($GameVersionIds)} | ConvertTo-Json -Compress
$result = Invoke-RestMethod -Method Post -Uri "https://wow.curseforge.com/api/projects/$ProjectId/upload-file" `
    -Headers $headers -Form @{metadata = $metadata; file = Get-Item -LiteralPath $zipPath}
Write-Output "Uploaded CurseForge file $($result.id). CurseForge moderation/release processing still applies."
