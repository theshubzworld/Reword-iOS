# Reword — Fast Reliable iPhone Installer (Uses Windows Apple Mobile Device Service relay — fixes usbipd muxError!)
param([switch]$V2)
$ErrorActionPreference = "Continue"
$usbipdExe = "C:\Program Files\usbipd-win\usbipd.exe"
. (Join-Path $PSScriptRoot 'Reword-WSL.ps1')
$ipaWSL = if ($V2) { './v2-build/xtool/RewordApp.ipa' } else { './xtool/RewordApp.ipa' }
if (!(Test-Path -LiteralPath (Join-Path $PSScriptRoot $ipaWSL))) {
    throw "Missing $ipaWSL. Build the package before installing."
}

Write-Host ""
Write-Host "=================================================" -ForegroundColor Cyan
Write-Host "  Reword — Fast iPhone Installer (Relay Mode)" -ForegroundColor Cyan
Write-Host "=================================================" -ForegroundColor Cyan
Write-Host ""

# Require Admin once for unbind + AppleMobileDeviceService + firewall + portproxy
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "Requesting Administrator permission (one-time WSL relay setup)..." -ForegroundColor Yellow
    $forward = if ($V2) { " -V2" } else { "" }
    $child = Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"$forward" -Verb RunAs -Wait -PassThru
    exit $child.ExitCode
}

# 1. Release iPhone from usbipd back to Windows
if (!$V2 -and (Test-Path $usbipdExe)) {
    Write-Host "[1/4] Releasing iPhone back to Windows..." -ForegroundColor Cyan
    & $usbipdExe detach --busid 3-4 2>$null | Out-Null
    & $usbipdExe unbind --busid 3-4 2>$null | Out-Null
}

# 2. Start Apple Mobile Device Service (listens on 127.0.0.1:27015)
Write-Host "[2/4] Starting Apple Mobile Device Service..." -ForegroundColor Cyan
Start-Service "Apple Mobile Device Service" -ErrorAction SilentlyContinue
Start-Sleep -Seconds 3

$listening = netstat -ano | Select-String ":27015"
if ($listening) {
    Write-Host "  OK: Apple Mobile Device Service listening on port 27015." -ForegroundColor Green
} else {
    Write-Host "  WARNING: Port 27015 not open yet — unplug & replug iPhone USB, keep it unlocked, tap Trust." -ForegroundColor Yellow
}

# 3. Allow WSL -> Windows port 27015 relay (one-time)
Write-Host "[3/4] Setting up WSL -> Windows port 27015 relay..." -ForegroundColor Cyan
$routeLine = (Invoke-RewordLinux -Directory $PSScriptRoot -Stage 'relay lookup' -Command @('ip','route','list','default')) -join " "
$wslHost = if ($routeLine -match "via\s+(\d+\.\d+\.\d+\.\d+)") { $matches[1] } else { "" }
if (-not $wslHost) {
    Write-Host "  ERROR: Could not detect WSL host IP from: $routeLine" -ForegroundColor Red
    Read-Host "Press Enter to exit"
    exit 1
}
Write-Host "  WSL host IP: $wslHost" -ForegroundColor DarkGray

# Allow inbound on port 27015 only from the WSL Hyper-V virtual adapter
$wslNic = Get-NetAdapter | Where-Object { $_.Name -like "*WSL*" } | Select-Object -First 1
if ($V2) {
    $wslAddress = ((Invoke-RewordLinux -Directory $PSScriptRoot -Stage 'WSL address lookup' -Command @('hostname','-I')) -join " ").Trim().Split(" ")[0]
    if ($wslAddress -notmatch '^\d+\.\d+\.\d+\.\d+$') { throw "Unable to determine RewordUbuntu IP." }
}
Remove-NetFirewallRule -DisplayName "Reword-WSL-usbmuxd" -ErrorAction SilentlyContinue
if ($V2) {
    New-NetFirewallRule -DisplayName "Reword-WSL-usbmuxd" -Direction Inbound -LocalAddress $wslHost -RemoteAddress $wslAddress -Protocol TCP -LocalPort 27015 -Action Allow -ErrorAction Stop | Out-Null
} elseif ($wslNic) {
    New-NetFirewallRule -DisplayName "Reword-WSL-usbmuxd" -Direction Inbound -InterfaceAlias $wslNic.Name -Protocol TCP -LocalPort 27015 -Action Allow | Out-Null
} else {
    New-NetFirewallRule -DisplayName "Reword-WSL-usbmuxd" -Direction Inbound -Profile Private -Protocol TCP -LocalPort 27015 -Action Allow | Out-Null
}

# Forward wslHost:27015 -> 127.0.0.1:27015
netsh interface portproxy delete v4tov4 listenport=27015 listenaddress=$wslHost 2>$null | Out-Null
netsh interface portproxy add v4tov4 listenport=27015 connectaddress=127.0.0.1 connectport=27015 listenaddress=$wslHost | Out-Null

# 4. Install RewordApp.ipa via xtool using Windows relay (zero usbipd hang!)
Write-Host "[4/4] Installing RewordApp.ipa onto your iPhone..." -ForegroundColor Green
try {
    Write-Host "Unlock your iPhone and tap Trust if prompted."
    Invoke-RewordLinux -Directory $PSScriptRoot -Stage 'iPhone installation' -Command @(
        "USBMUXD_SOCKET_ADDRESS=$($wslHost):27015", 'xtool', 'install', '--usb', $ipaWSL
    )
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    Read-Host "Press Enter to close"
    exit 1
}

Write-Host ""
Write-Host "=================================================" -ForegroundColor Green
Write-Host "  If you see [Installing] 100% & [Verifying] 100%:" -ForegroundColor Green
Write-Host "  1. On iPhone: Settings -> General -> VPN & Device Management -> Trust Apple ID"
Write-Host "  2. Settings -> Privacy & Security -> Developer Mode -> ON (if off)"
Write-Host "  3. Settings -> General -> Keyboard -> Keyboards -> Add New Keyboard -> Reword -> Allow Full Access"
Write-Host "=================================================" -ForegroundColor Green
Write-Host ""
Read-Host "Press Enter to close"
exit 0
