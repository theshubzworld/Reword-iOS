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
