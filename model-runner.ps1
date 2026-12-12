#Requires -Version 7.0

$Host.UI.RawUI.WindowTitle = 'Docker Model Runner'
. "$PSScriptRoot\common.ps1"

function Get-InstalledModel {
    $json = docker model ls --json | Out-String
    if ($LASTEXITCODE -ne 0) { throw 'Docker Model Runner is not responding. Check that it is enabled in the Docker Desktop settings.' }
    foreach ($model in ($json | ConvertFrom-Json)) {
        foreach ($tag in $model.tags) {
            [pscustomobject]@{
                Name       = $tag -replace '^docker\.io/', ''
                Parameters = $model.config.parameters
                Size       = $model.config.size
            }
        }
    }
}

function Start-Chat([string]$Name) {
    Write-Host "`nChatting with $Name (type /bye to return to the menu)" -ForegroundColor Cyan
    docker model run $Name
    if ($LASTEXITCODE -ne 0) { Write-Host "The model $Name stopped with an error." -ForegroundColor Red }
}

try {
    Start-DockerEngine
    while ($true) {
        $models = @(Get-InstalledModel | Sort-Object Name)
        Write-Host "`n=== Docker Model Runner ===" -ForegroundColor Cyan
        if ($models.Count -eq 0) { Write-Host '  No model installed yet.' }
        for ($i = 0; $i -lt $models.Count; $i++) {
            Write-Host ('  [{0}] {1}  ({2}, {3})' -f ($i + 1), $models[$i].Name, $models[$i].Parameters, $models[$i].Size)
        }
        Write-Host '  [D] Download another model'
        Write-Host '  [S] Search for models'
        Write-Host '  [Q] Quit'
        $choice = "$(Read-Host 'Your choice')".Trim()
        $number = 0

        if ($choice -eq 'q') { break }
        elseif ($choice -eq 's') {
            $term = "$(Read-Host 'Search term (for example: qwen)')".Trim()
            if ($term -match '^\w[\w .-]*$') {
                docker model search $term
                Write-Host 'Tip: choose a model whose BACKEND column says llama.cpp; vllm needs an NVIDIA GPU.' -ForegroundColor Yellow
            }
            elseif ($term) { Write-Host 'Invalid search term.' -ForegroundColor Yellow }
        }
        elseif ($choice -eq 'd') {
            $name = "$(Read-Host 'Model name (for example: ai/smollm2), or Enter to cancel')".Trim()
            if ($name -match '^\w[\w./:-]*$') {
                docker model pull $name
                if ($LASTEXITCODE -eq 0) { Start-Chat $name }
                else { Write-Host 'Download failed. Check the name and your free disk space.' -ForegroundColor Red }
            }
            elseif ($name) { Write-Host 'Invalid model name.' -ForegroundColor Yellow }
        }
        elseif ([int]::TryParse($choice, [ref]$number) -and $number -ge 1 -and $number -le $models.Count) {
            Start-Chat $models[$number - 1].Name
        }
        else { Write-Host 'Invalid choice.' -ForegroundColor Yellow }
    }
} catch {
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    Read-Host 'Press Enter to close'
    exit 1
}
