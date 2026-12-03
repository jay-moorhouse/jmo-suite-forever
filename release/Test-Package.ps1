param([string]$ZipPath)
$ErrorActionPreference = 'Stop'
$suiteRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$toc = Get-Content -LiteralPath (Join-Path $suiteRoot 'JmoSuite.toc')
$version = (($toc | Where-Object { $_ -match '^## Version: ' }) -split ': ', 2)[1]
if (-not $ZipPath) { $ZipPath = Join-Path $suiteRoot "dist/JmoSuite-$version.zip" }
$ZipPath = [IO.Path]::GetFullPath($ZipPath)
Add-Type -AssemblyName System.IO.Compression
$archive = [IO.Compression.ZipFile]::OpenRead($ZipPath)
try {
    $names = @($archive.Entries.FullName)
    if (@($names | Sort-Object -Unique).Count -ne $names.Count) { throw 'Duplicate archive paths.' }
    foreach ($entry in $archive.Entries) {
        if ($entry.FullName -notmatch '^JmoSuite/[^/]+$' -or $entry.FullName.Contains('..')) { throw 'Invalid addon archive path.' }
        $relativePath = $entry.FullName.Substring('JmoSuite/'.Length)
        $allowed = [IO.Path]::GetExtension($relativePath) -in @('.lua','.toc','.xml','.tga','.blp','.ogg','.mp3','.wav') -or
            $relativePath -in @('LICENSE.txt','README.txt','NOTICE.txt','CHANGELOG.txt')
        if (-not $allowed) { throw "Non-runtime file in archive: $relativePath" }
        $source = Join-Path $suiteRoot $relativePath
        if (-not (Test-Path -LiteralPath $source -PathType Leaf)) { throw "Archive file has no source: $relativePath" }
        $inputStream = $entry.Open()
        try {
            $packedHash = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($inputStream))
            if ($packedHash -ne (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash) { throw "Untested archive content: $relativePath" }
        } finally { $inputStream.Dispose() }
    }
    $required = @('JmoSuite.toc','Bindings.xml','LICENSE.txt','README.txt','NOTICE.txt','CHANGELOG.txt') +
        @($toc | Where-Object { $_.Trim() -and -not $_.Trim().StartsWith('#') } | ForEach-Object { $_.Trim() })
    foreach ($file in $required) { if ($names -notcontains "JmoSuite/$file") { throw "Missing archive file: $file" } }
    Write-Output "PASS: $($names.Count) package files match source; TOC, license, documentation and addon folder verified."
} finally { $archive.Dispose() }
