# Reword — One-Click iPhone Setup & Deploy Helper
$ErrorActionPreference = "Continue"
$usbipdExe = "C:\Program Files\usbipd-win\usbipd.exe"
$deployShWSL = "/mnt/d/AI GENRATION/MY WEB APPS/AI TOOLS PC/App Ideas/Reword/reword-deploy.sh"

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  Reword — iPhone Installer (xtool v2)" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Step 1: Ensure usbipd-win is installed
if (-not (Test-Path $usbipdExe)) {
    Write-Host "[1/4] Installing usbipd-win (click Yes if Windows asks for permission)..." -ForegroundColor Yellow
    Start-Process msiexec.exe -ArgumentList '/i "D:\WSL\downloads\usbipd-win_5.3.0_x64.msi"' -Wait
} else {
    Write-Host "[1/4] usbipd-win is already installed." -ForegroundColor Green
}

# Step 2: Release AppleMobileDeviceService & attach iPhone USB to RewordUbuntu
Write-Host ""
Write-Host "[2/4] Connecting your iPhone to WSL (RewordUbuntu)..." -ForegroundColor Yellow
$wslKeeper = $null
if (Test-Path $usbipdExe) {
    $listLines = & $usbipdExe list
    $iphoneLine = $listLines | Where-Object { $_ -match "05ac:12a8" } | Select-Object -First 1
    $busid = $null
    if ($iphoneLine -and ($iphoneLine -match "^\s*(\d+-\d+)")) {
        $busid = $matches[1]
        Write-Host "  Auto-detected iPhone BUSID: $busid" -ForegroundColor Green
    } else {
        $listLines | ForEach-Object { Write-Host $_ }
        $busid = Read-Host "Enter your iPhone BUSID from the list above"
    }

    if ($busid) {
        Write-Host "  Waking up RewordUbuntu..." -ForegroundColor Cyan
        $wslKeeper = Start-Process -FilePath "wsl.exe" -ArgumentList "-d RewordUbuntu -u root -- sleep 600" -WindowStyle Hidden -PassThru
        Start-Sleep -Seconds 2

        if ($iphoneLine -match "Attached") {
            Write-Host "  iPhone $busid is already attached to WSL!" -ForegroundColor Green
        } else {
            Write-Host "  Requesting one-time Admin permission to hand iPhone USB ($busid) from Windows to WSL..." -ForegroundColor Yellow
            $elevCmd = "Stop-Service 'Apple Mobile Device Service' -ErrorAction SilentlyContinue; & '$usbipdExe' bind --force --busid $busid; Start-Sleep -Milliseconds 600"
            $isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
            if ($isAdmin) {
                Invoke-Expression $elevCmd
            } else {
                Start-Process -FilePath "powershell.exe" -ArgumentList "-NoProfile -Command `"$elevCmd`"" -Verb RunAs -Wait
            }

            Write-Host "  Attaching $busid to RewordUbuntu..." -ForegroundColor Cyan
            & $usbipdExe attach --wsl --busid $busid
        }
    }
}

# Step 3 & 4: Login + Deploy via clean LF bash script
Write-Host ""
wsl -d RewordUbuntu -u root -- bash -c "sed -i 's/\r$//' '$deployShWSL' && chmod +x '$deployShWSL' && '$deployShWSL'"

if ($wslKeeper -and -not $wslKeeper.HasExited) {
    Stop-Process -Id $wslKeeper.Id -Force -ErrorAction SilentlyContinue
}

Write-Host ""
Write-Host "Done! On your iPhone:" -ForegroundColor Green
Write-Host "  1. First time: Settings -> General -> VPN & Device Management -> Trust your Apple ID"
Write-Host "  2. Enable keyboard: Settings -> General -> Keyboard -> Keyboards -> Add New Keyboard -> Reword -> Allow Full Access"
Write-Host ""
Read-Host "Press Enter to close"
