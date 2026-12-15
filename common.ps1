# Shared by the other scripts. Works with Windows PowerShell 5.1 and PowerShell 7.

function Start-DockerEngine {
    docker info 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) { return }
    Write-Verbose 'Starting Docker Desktop, please wait...'  # the windows show their own message
    docker desktop start 2>$null | Out-Null
    for ($i = 0; $i -lt 60; $i++) {
        docker info 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) { return }
        Start-Sleep -Seconds 3
    }
    throw 'Docker Desktop did not start. Open it manually, then try again.'
}

# Turns any error into a clear sentence and a kind, which chooses the icon: docker, network, disk, missing, wait or warning
function Resolve-Problem($ErrorRecord) {
    $text = $ErrorRecord.Exception.GetBaseException().Message
    for ($e = $ErrorRecord.Exception; $e; $e = $e.InnerException) {
        if ($e -is [System.Management.Automation.CommandNotFoundException]) {
            return @{ Kind = 'docker'; Text = 'Docker was not found on this PC. Install Docker Desktop, then try again.' }
        }
        if ($e.GetType().Name -match '^(WebException|HttpRequestException|HttpResponseException|SocketException|TaskCanceledException|TimeoutException)$') {
            if ($e.Response -and [int]$e.Response.StatusCode -in 403, 429) { return @{ Kind = 'wait'; Text = 'Docker Hub refuses more requests for now. Try again in a few minutes.' } }
            if ($e.Response -and [int]$e.Response.StatusCode -ge 400) { return @{ Kind = 'warning'; Text = "Docker Hub answered with error $([int]$e.Response.StatusCode). Try again later." } }
            return @{ Kind = 'network'; Text = 'Docker Hub cannot be reached. Check your Internet connection, then try again.' }
        }
    }
    $kind = switch -Regex ($text) {
        'disk is full|no space' { 'disk'; break }
        'Internet connection' { 'network'; break }
        ' does not exist\.' { 'missing'; break }
        'Docker Desktop did not start|is not responding|model cannot be reached' { 'docker'; break }
        default { 'warning' }
    }
    return @{ Kind = $kind; Text = $text }
}
