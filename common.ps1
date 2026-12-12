# Shared by the other scripts. Works with Windows PowerShell 5.1 and PowerShell 7.

function Start-DockerEngine {
    docker info 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) { return }
    Write-Host 'Starting Docker Desktop, please wait...'
    docker desktop start 2>$null | Out-Null
    for ($i = 0; $i -lt 60; $i++) {
        docker info 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) { return }
        Start-Sleep -Seconds 3
    }
    throw 'Docker Desktop did not start. Open it manually, then try again.'
}
