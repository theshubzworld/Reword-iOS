# Keep WSL arguments separate. No shell should parse the Windows PATH or project name.
function Invoke-RewordLinux {
    param(
        [Parameter(Mandatory)][string[]]$Command,
        [string]$Directory = $PSScriptRoot,
        [Parameter(Mandatory)][string]$Stage
    )
    $wsl = Join-Path $env:SystemRoot 'System32\wsl.exe'
    $linuxPath = '/root/.local/share/swiftly/toolchains/6.4.4/usr/bin:/root/.local/share/swiftly/bin:/root/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin'
    $arguments = @('-d','RewordUbuntu','-u','root','--cd',$Directory,'--exec','/usr/bin/env',"PATH=$linuxPath") + $Command
    & $wsl @arguments
    if ($LASTEXITCODE -ne 0) {
        throw "RewordUbuntu failed during $Stage (exit $LASTEXITCODE). See the output above."
    }
}

# Retry only the transient signing-header failure, before device installation.
# Stream xtool's output without saving account or device data in a log.
function Invoke-RewordPhoneInstall {
    param(
        [Parameter(Mandatory)][string]$RelayHost,
        [Parameter(Mandatory)][string]$Archive,
        [string]$Directory = $PSScriptRoot
    )
    $delays = @(15, 45)
    $command = @("USBMUXD_SOCKET_ADDRESS=${RelayHost}:27015", 'xtool', 'install', '--usb', $Archive)
    for ($attempt = 0; $attempt -le $delays.Count; $attempt++) {
        $gatewayFailure = $false
        $installStarted = $false
        try {
            Invoke-RewordLinux -Directory $Directory -Stage 'iPhone installation' -Command $command 2>&1 |
                ForEach-Object {
                    $line = $_.ToString()
                    if ($line -match 'POST https://ani\.sidestore\.io/v3/get_headers failed: HTTP 502\b') {
                        $gatewayFailure = $true
                    }
                    if ($line -match '\[(Installing|Verifying)\]') { $installStarted = $true }
                    Write-Host $line
                }
            return
        } catch {
            if (!$gatewayFailure -or $installStarted) { throw }
            if ($attempt -eq $delays.Count) {
                throw 'SideStore signing headers are still unavailable (HTTP 502). Keep the IPA and retry the installer later. No rebuild is needed.'
            }
            $delay = $delays[$attempt]
            Write-Host "SideStore signing returned 502. Retrying in $delay seconds. Keep the same iPhone connected and unlocked." -ForegroundColor Yellow
            Start-Sleep -Seconds $delay
        }
    }
}
