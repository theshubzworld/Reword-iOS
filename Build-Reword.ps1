# Windows PowerShell 5.1. Use -Install to run the existing USB relay after a successful build.
[CmdletBinding()]
param([switch]$Install)
$ErrorActionPreference = "Stop"
$project = $PSScriptRoot
$staging = Join-Path $project "v2-build"
$script = Join-Path $project 'Tests\verify.py'
$archive = Join-Path $staging 'xtool\RewordApp.ipa'
$python = (Get-Command python.exe -ErrorAction Stop).Source
& $python $script
if ($LASTEXITCODE -ne 0) { throw "Reword source checks failed." }
. (Join-Path $project 'Reword-WSL.ps1')
Invoke-RewordLinux -Stage 'xtool and Swift lookup' -Directory $project -Command @('/usr/bin/which','xtool','swiftc')

# Keep the working v1 IPA and its build cache untouched.
New-Item -ItemType Directory -Path $staging -Force | Out-Null
foreach ($item in 'Sources','Support','Tests','Package.swift','xtool.yml') {
    Copy-Item -LiteralPath (Join-Path $project $item) -Destination $staging -Recurse -Force
}
Write-Host 'Running Swift checks and building Reword 2.0...' -ForegroundColor Cyan
$started = [DateTime]::UtcNow.AddSeconds(-2)
Invoke-RewordLinux -Stage 'Swift test compilation' -Directory $staging -Command @(
    'swiftc','-swift-version','5','Sources/RewordCore/EditGuard.swift', 'Sources/RewordCore/DraftScan.swift',
    'Sources/RewordCore/LocalToneRadar.swift','Tests/main.swift','-o','./core-checks'
)
Invoke-RewordLinux -Stage 'Swift tests' -Directory $staging -Command @('./core-checks')
Invoke-RewordLinux -Stage 'IPA build' -Directory $staging -Command @('xtool','dev','build','--ipa')
if (!(Test-Path -LiteralPath $archive) -or (Get-Item -LiteralPath $archive).LastWriteTimeUtc -lt $started) {
    throw "xtool did not produce a fresh RewordApp.ipa."
}
& $python $script $archive
if ($LASTEXITCODE -ne 0) { throw "IPA checks failed. The phone was not changed." }
Write-Host "Verified package: $archive" -ForegroundColor Green
if ($Install) {
    & (Join-Path $project 'Install-Reword-Fast.ps1') -V2
    if ($LASTEXITCODE -ne 0) { throw "Reword installation did not complete." }
}
