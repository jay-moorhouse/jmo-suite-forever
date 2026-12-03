# Read-only setup check. This script never uploads, updates, or publishes a file.
$ErrorActionPreference = 'Stop'
if (-not $env:CURSEFORGE_API_TOKEN) { throw 'Add CURSEFORGE_API_TOKEN as a GitHub repository secret under Settings > Secrets and variables > Actions.' }
if ($env:CF_PROJECT_ID -notmatch '^\d+$' -or [long]$env:CF_PROJECT_ID -le 0) {
    throw 'Add CF_PROJECT_ID as a GitHub repository variable under Settings > Secrets and variables > Actions > Variables.'
}
$response = Invoke-RestMethod -Method Get -Uri 'https://wow.curseforge.com/api/game/versions' `
    -Headers @{'X-Api-Token' = $env:CURSEFORGE_API_TOKEN}
if (-not $response) { throw 'CurseForge returned no supported game versions.' }
Write-Output "PASS: CurseForge accepted the read-only version-list request; publishing project ID $env:CF_PROJECT_ID is configured. No upload was performed."
