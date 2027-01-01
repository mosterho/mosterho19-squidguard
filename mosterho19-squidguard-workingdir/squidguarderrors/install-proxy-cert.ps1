# Self-elevate to Administrator if not already running as Admin
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process powershell.exe "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    exit
}

# String "wpad" will be replaced with the actual SERVER_IP during installation via install-step-one.sh
$CertUrl  = "http://wpad/rootCA.crt"
$TempCert = "$env:TEMP\ess-rootCA.crt"

try {
    Write-Host "Downloading Root CA certificate from $CertUrl..." -ForegroundColor Cyan
    Invoke-WebRequest -Uri $CertUrl -OutFile $TempCert -UseBasicParsing

    Write-Host "Installing into Local Machine Trusted Root Certification Authorities..." -ForegroundColor Cyan
    Import-Certificate -FilePath $TempCert -CertStoreLocation "Cert:\LocalMachine\Root" | Out-Null

    # Enable Firefox to trust Windows Trusted Root certificates automatically
    $FirefoxDir  = "C:\Program Files\Mozilla Firefox"
    $FirefoxDist = "$FirefoxDir\distribution"
    if (Test-Path $FirefoxDir) {
        New-Item -ItemType Directory -Path $FirefoxDist -Force | Out-Null
        '{"policies":{"Certificates":{"ImportEnterpriseRoots":true}}}' | Set-Content "$FirefoxDist\policies.json" -Encoding UTF8
        Write-Host "Configured Mozilla Firefox to trust Windows Enterprise Roots." -ForegroundColor Cyan
    }

    Write-Host "Success! Proxy Root CA installed. Please restart your browser." -ForegroundColor Green
}
catch {
    Write-Host "Error installing certificate: $_" -ForegroundColor Red
}
finally {
    Remove-Item $TempCert -Force -ErrorAction SilentlyContinue
}

Read-Host "Press Enter to exit"
