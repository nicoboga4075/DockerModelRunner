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
    if ($LASTEXITCODE -ne 0) {
        Write-Host "The model $Name stopped with an error." -ForegroundColor Red
        Read-Host 'Press Enter to return to the menu' | Out-Null
    }
}

function Read-Number([string]$Prompt, [int]$Max) {
    $n = 0
    $answer = "$(Read-Host $Prompt)".Trim()
    if ([int]::TryParse($answer, [ref]$n) -and $n -ge 1 -and $n -le $Max) { return $n }
    return 0
}

# Searches the "ai" catalog of Docker Hub and returns the name of the chosen model, or nothing.
# Only lists chat models in GGUF format (llama.cpp) that fit in half of the memory of this PC.
function Select-HubModel([string]$Term) {
    $url = "https://hub.docker.com/v2/namespaces/ai/repositories?page_size=100&name=$([uri]::EscapeDataString($Term))"
    $found = @((Invoke-RestMethod $url -TimeoutSec 20).results | Where-Object {
        $_.name -notmatch 'vllm|safetensors|mlx|embed|rerank|image'
    } | Sort-Object pull_count -Descending | Select-Object -First 20)
    if ($found.Count -eq 0) { $script:notice = "No model found for '$Term'."; return }

    Write-Host "`nModels matching '$Term' on Docker Hub:" -ForegroundColor Cyan
    for ($i = 0; $i -lt $found.Count; $i++) { Write-Host ('  [{0}] ai/{1}' -f ($i + 1), $found[$i].name) }
    $n = Read-Number 'Model number, or Enter to cancel' $found.Count
    if (-not $n) { return }
    $repo = $found[$n - 1].name

    $maxSize = (Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 2
    $tags = @((Invoke-RestMethod "https://hub.docker.com/v2/namespaces/ai/repositories/$repo/tags?page_size=100" -TimeoutSec 20).results |
        Where-Object { $_.name -notmatch 'safetensors|mlx|vllm|latest|nvfp4|mxfp8|mtp|f16|iq\d|_XL' -and $_.full_size -gt 0 -and $_.full_size -le $maxSize } |
        Sort-Object full_size, { $_.name.Length } | Group-Object full_size | ForEach-Object { $_.Group[0] } | Sort-Object full_size)
    if ($tags.Count -eq 0) { $script:notice = "No version of ai/$repo fits in the memory of this PC."; return }

    Write-Host "`nVersions of ai/$repo that fit this PC:" -ForegroundColor Cyan
    for ($i = 0; $i -lt $tags.Count; $i++) { Write-Host ('  [{0}] {1}  ({2:N1} GB)' -f ($i + 1), $tags[$i].name, ($tags[$i].full_size / 1GB)) }
    $n = Read-Number 'Version number to download, or Enter to cancel' $tags.Count
    if ($n) { "ai/${repo}:$($tags[$n - 1].name)" }
}

function Install-Model([string]$Name) {
    docker model pull $Name
    if ($LASTEXITCODE -eq 0) { Start-Chat $Name }
    else {
        Write-Host 'Download failed. Check the name and your free disk space.' -ForegroundColor Red
        Read-Host 'Press Enter to return to the menu' | Out-Null
    }
}

$script:notice = ''
try {
    Start-DockerEngine
    while ($true) {
        $models = @(Get-InstalledModel | Sort-Object Name)
        # Redraw the menu on a clean screen instead of printing it again below the previous one
        if (-not [Console]::IsOutputRedirected) { Clear-Host }
        Write-Host '=== Docker Model Runner ===' -ForegroundColor Cyan
        if ($models.Count -eq 0) { Write-Host '  No model installed yet.' }
        for ($i = 0; $i -lt $models.Count; $i++) {
            Write-Host ('  [{0}] {1}  ({2}, {3})' -f ($i + 1), $models[$i].Name, $models[$i].Parameters, $models[$i].Size)
        }
        Write-Host '  [D] Download another model'
        Write-Host '  [S] Search for models'
        Write-Host '  [Q] Quit'
        if ($script:notice) { Write-Host $script:notice -ForegroundColor Yellow; $script:notice = '' }
        $choice = "$(Read-Host 'Your choice')".Trim()
        $number = 0

        if ($choice -eq 'q') { break }
        elseif ($choice -eq 's') {
            $term = "$(Read-Host 'Search term (for example: qwen)')".Trim()
            if ($term -match '^\w[\w .-]*$') {
                try { $name = Select-HubModel $term } catch { $name = $null; $script:notice = "Search failed: $($_.Exception.Message)" }
                if ($name) { Install-Model $name }
            }
            elseif ($term) { $script:notice = 'Invalid search term.' }
        }
        elseif ($choice -eq 'd') {
            $name = "$(Read-Host 'Model name (for example: ai/smollm2), or Enter to cancel')".Trim()
            if ($name -match '^\w[\w./:-]*$') {
                Install-Model $name
            }
            elseif ($name) { $script:notice = 'Invalid model name.' }
        }
        elseif ([int]::TryParse($choice, [ref]$number) -and $number -ge 1 -and $number -le $models.Count) {
            Start-Chat $models[$number - 1].Name
        }
        elseif ($choice) { $script:notice = 'Invalid choice.' }
    }
} catch {
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    Read-Host 'Press Enter to close'
    exit 1
}
