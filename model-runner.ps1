# Docker Model Runner: choose, search, download and chat with local AI models.
# Works with Windows PowerShell 5.1 and PowerShell 7.
# Keep this file in plain ASCII: PowerShell 5.1 misreads accents and symbols in files saved without a BOM.

$Host.UI.RawUI.WindowTitle = 'Docker Model Runner'
$ProgressPreference = 'SilentlyContinue'
. "$PSScriptRoot\common.ps1"

$script:notice = ''
$script:memory = 0
$sym = @{
    H = [string][char]0x2500; V = [string][char]0x2502
    TL = [string][char]0x250C; TR = [string][char]0x2510; BL = [string][char]0x2514; BR = [string][char]0x2518
    Pointer = [string][char]0x25BA; Up = [string][char]0x2191; Down = [string][char]0x2193; Dots = [string][char]0x2026
}

# ---------- Display ----------

function Get-PanelWidth { [Math]::Max(30, [Math]::Min(78, [Console]::WindowWidth - 4)) }

function Limit-Text([string]$Text, [int]$Length) {
    if ($Text.Length -gt $Length) { return $Text.Substring(0, [Math]::Max(0, $Length - 1)) + $sym.Dots }
    return $Text.PadRight($Length)
}

function Format-Size([double]$Bytes) {
    [string]::Format([cultureinfo]::InvariantCulture, '{0:N1} GB', $Bytes / 1GB)
}

function Show-Header([string]$Subtitle) {
    Clear-Host
    $w = Get-PanelWidth
    $line = $sym.H * ($w - 2)
    Write-Host ''
    Write-Host "  $($sym.TL)$line$($sym.TR)" -ForegroundColor DarkCyan
    foreach ($row in @(@('DOCKER MODEL RUNNER', 'Cyan'), @($Subtitle, 'Gray'))) {
        Write-Host "  $($sym.V)" -ForegroundColor DarkCyan -NoNewline
        Write-Host ('  ' + (Limit-Text $row[0] ($w - 4))) -ForegroundColor $row[1] -NoNewline
        Write-Host $sym.V -ForegroundColor DarkCyan
    }
    Write-Host "  $($sym.BL)$line$($sym.BR)" -ForegroundColor DarkCyan
    Write-Host ''
}

function New-Title([string]$Text) { [pscustomobject]@{ Kind = 'title'; Text = $Text; Detail = ''; Key = ''; Value = $null } }
function New-Item2([string]$Text, [string]$Detail, [string]$Key, $Value) {
    [pscustomobject]@{ Kind = 'item'; Text = $Text; Detail = $Detail; Key = $Key; Value = $Value }
}

function Write-Row($Row, [bool]$Selected) {
    $w = Get-PanelWidth
    if ($Row.Kind -eq 'title') {
        Write-Host ('  ' + (Limit-Text $Row.Text $w)) -ForegroundColor DarkCyan
        return
    }
    $key = if ($Row.Key) { "[$($Row.Key.ToUpper())]" } else { '   ' }
    $detailWidth = [Math]::Min(24, [int]($w / 3))
    $text = Limit-Text $Row.Text ($w - $detailWidth - 8)
    $detail = $Row.Detail
    if ($detail.Length -gt $detailWidth) { $detail = Limit-Text $detail $detailWidth }
    $detail = $detail.PadLeft($detailWidth)
    $mark = if ($Selected) { $sym.Pointer } else { ' ' }
    $content = " $mark $key $text$detail"
    Write-Host '  ' -NoNewline
    if ($Selected) { Write-Host $content -ForegroundColor Black -BackgroundColor Cyan }
    else { Write-Host $content -ForegroundColor Gray }
}

# Shows a list to browse with the arrow keys and returns the value of the chosen row ($null when cancelled).
function Show-Menu([string]$Subtitle, [object[]]$Rows, [switch]$NoCancel) {
    $choices = @(for ($i = 0; $i -lt $Rows.Count; $i++) { if ($Rows[$i].Kind -eq 'item') { $i } })
    $position = 0
    $redraw = $true
    [Console]::CursorVisible = $false
    try {
        while ($true) {
            $size = "$([Console]::WindowWidth)x$([Console]::WindowHeight)"
            if ($redraw -or $size -ne $lastSize) {
                Show-Header $Subtitle
                $top = [Console]::CursorTop
                $visible = [Math]::Max(3, [Math]::Min($Rows.Count, [Console]::WindowHeight - $top - 5))
                $first = 0
                $lastSize = $size
                $redraw = $false
                $footer = $true
            }
            $current = $choices[$position]
            if ($position -eq 0) { $first = 0 }
            elseif ($current -lt $first) { $first = $current }
            elseif ($current -ge $first + $visible) { $first = $current - $visible + 1 }

            [Console]::SetCursorPosition(0, $top)
            for ($i = $first; $i -lt $first + $visible; $i++) { Write-Row $Rows[$i] ($i -eq $current) }
            if ($footer) {
                Write-Host ''
                if ($script:notice) { Write-Host "  $($script:notice)" -ForegroundColor Yellow; $script:notice = '' } else { Write-Host '' }
                $help = "  $($sym.Up)$($sym.Down) Move   Enter Select"
                if (-not $NoCancel) { $help += '   Esc Back' }
                Write-Host $help -ForegroundColor DarkGray -NoNewline
                $footer = $false
            }

            $key = [Console]::ReadKey($true)
            switch ($key.Key) {
                'UpArrow' { $position = ($position - 1 + $choices.Count) % $choices.Count; continue }
                'DownArrow' { $position = ($position + 1) % $choices.Count; continue }
                'PageUp' { $position = [Math]::Max(0, $position - $visible); continue }
                'PageDown' { $position = [Math]::Min($choices.Count - 1, $position + $visible); continue }
                'Home' { $position = 0; continue }
                'End' { $position = $choices.Count - 1; continue }
                'Enter' { return $Rows[$current].Value }
                'Escape' { if (-not $NoCancel) { return $null } }
                default {
                    $pressed = [string]$key.KeyChar
                    if ($pressed.Trim()) {
                        foreach ($c in $choices) { if ($Rows[$c].Key -eq $pressed) { return $Rows[$c].Value } }
                    }
                }
            }
        }
    }
    finally { [Console]::CursorVisible = $true }
}

function Read-Text([string]$Subtitle, [string]$Example) {
    Show-Header $Subtitle
    Write-Host "  Example: $Example" -ForegroundColor DarkGray
    Write-Host '  Leave empty and press Enter to go back.' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host "  $($sym.Pointer) " -ForegroundColor Cyan -NoNewline
    return "$([Console]::ReadLine())".Trim()
}

function Wait-Return([string]$Message) {
    Write-Host ''
    Write-Host "  $Message" -ForegroundColor Red
    Write-Host '  Press Enter to return to the menu' -ForegroundColor DarkGray -NoNewline
    [Console]::ReadLine() | Out-Null
}

# ---------- Models ----------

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
    Show-Header "Chatting with $Name"
    Write-Host '  Type your message and press Enter. Type /bye to return to the menu.' -ForegroundColor DarkGray
    Write-Host ''
    docker model run $Name
    if ($LASTEXITCODE -ne 0) { Wait-Return "The model $Name stopped with an error." }
}

function Install-Model([string]$Name) {
    Show-Header "Downloading $Name"
    docker model pull $Name
    if ($LASTEXITCODE -eq 0) { Start-Chat $Name }
    else { Wait-Return 'Download failed. Check the name and your free disk space.' }
}

# Searches the "ai" catalog of Docker Hub and returns the name of the chosen model, or nothing.
# Only lists chat models in GGUF format (llama.cpp) that fit in half of the memory of this PC.
function Select-HubModel([string]$Term) {
    $api = 'https://hub.docker.com/v2/namespaces/ai/repositories'
    Show-Header "Searching Docker Hub for '$Term'$($sym.Dots)"
    $found = @((Invoke-RestMethod "$api`?page_size=100&name=$([uri]::EscapeDataString($Term))" -TimeoutSec 20).results |
        Where-Object { $_.name -notmatch 'vllm|safetensors|mlx|embed|rerank|image' } |
        Sort-Object pull_count -Descending | Select-Object -First 30)
    if ($found.Count -eq 0) { $script:notice = "No model found for '$Term'."; return }

    $rows = @(New-Title 'MODELS') + @($found | ForEach-Object { New-Item2 "ai/$($_.name)" ('{0} downloads' -f $_.pull_count) '' $_.name })
    $repo = Show-Menu "Docker Hub: results for '$Term'" $rows
    if (-not $repo) { return }

    Show-Header "Loading the versions of ai/$repo$($sym.Dots)"
    $tags = @((Invoke-RestMethod "$api/$repo/tags?page_size=100" -TimeoutSec 20).results |
        Where-Object { $_.name -notmatch 'safetensors|mlx|vllm|latest|nvfp4|mxfp8|mtp|f16|iq\d|_XL' -and $_.full_size -gt 0 -and $_.full_size -le ($script:memory / 2) } |
        Sort-Object full_size, { $_.name.Length } | Group-Object full_size | ForEach-Object { $_.Group[0] } | Sort-Object full_size)
    if ($tags.Count -eq 0) { $script:notice = "No version of ai/$repo fits in the memory of this PC."; return }

    $rows = @(New-Title 'VERSIONS THAT FIT THIS PC') + @($tags | ForEach-Object { New-Item2 $_.name (Format-Size $_.full_size) '' $_.name })
    $tag = Show-Menu "ai/$repo - choose a version to download" $rows
    if ($tag) { "ai/${repo}:$tag" }
}

# ---------- Main menu ----------

try {
    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { throw 'This script must run in a console window.' }
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    Show-Header "Connecting to Docker$($sym.Dots)"
    Start-DockerEngine
    $script:memory = (Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory

    while ($true) {
        $models = @(Get-InstalledModel | Sort-Object Name)
        $rows = @(New-Title 'INSTALLED MODELS')
        if ($models.Count -eq 0) { $rows += New-Title '   No model yet: search for one below.' }
        for ($i = 0; $i -lt $models.Count; $i++) {
            $key = if ($i -lt 9) { "$($i + 1)" } else { '' }
            $rows += New-Item2 $models[$i].Name "$($models[$i].Parameters)  $($models[$i].Size)" $key "model $($models[$i].Name)"
        }
        $rows += New-Title ''
        $rows += New-Title 'ACTIONS'
        $rows += New-Item2 'Search Docker Hub' '' 's' 'search'
        $rows += New-Item2 'Download a model by name' '' 'd' 'download'
        $rows += New-Item2 'Quit' '' 'q' 'quit'

        $free = (New-Object System.IO.DriveInfo $env:SystemDrive).AvailableFreeSpace
        $choice = Show-Menu "Memory: $(Format-Size $script:memory)   Free disk space: $(Format-Size $free)" $rows -NoCancel

        if ($choice -eq 'quit') { Clear-Host; break }
        elseif ($choice -eq 'search') {
            $term = Read-Text 'Search Docker Hub' 'qwen'
            if ($term -match '^\w[\w .-]*$') {
                $name = $null
                try { $name = Select-HubModel $term } catch { $script:notice = "Search failed: $($_.Exception.Message)" }
                if ($name) { Install-Model $name }
            }
            elseif ($term) { $script:notice = 'Invalid search term.' }
        }
        elseif ($choice -eq 'download') {
            $name = Read-Text 'Download a model by name' 'ai/smollm2'
            if ($name -match '^\w[\w./:-]*$') { Install-Model $name }
            elseif ($name) { $script:notice = 'Invalid model name.' }
        }
        elseif ($choice -like 'model *') { Start-Chat $choice.Substring(6) }
    }
}
catch {
    Write-Host ''
    Write-Host "  Error: $($_.Exception.Message)" -ForegroundColor Red
    Read-Host '  Press Enter to close' | Out-Null
    exit 1
}
