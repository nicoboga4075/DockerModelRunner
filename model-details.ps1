# What the window knows about this PC and about each model: hardware, model card, and the ranking and scores of LLM Stats.
# Loaded by model-runner-app.ps1. The script blocks run in the background and answer through Send.

# Flags made of three equal bands, by country: upright or lying, then the colors. Other countries show no flag.
$flags = @{
    FR = 'upright', '#0055A4', '#FFFFFF', '#EF4135'; IT = 'upright', '#009246', '#FFFFFF', '#CE2B37'; BE = 'upright', '#000000', '#FDDA24', '#EF3340'
    IE = 'upright', '#169B62', '#FFFFFF', '#FF883E'; RO = 'upright', '#002B7F', '#FCD116', '#CE1126'; DE = 'lying', '#000000', '#DD0000', '#FFCE00'
    NL = 'lying', '#AE1C28', '#FFFFFF', '#21468B'; LU = 'lying', '#EF3340', '#FFFFFF', '#00A3E0'; AT = 'lying', '#C8102E', '#FFFFFF', '#C8102E'
    HU = 'lying', '#CE2939', '#FFFFFF', '#477050'; BG = 'lying', '#FFFFFF', '#00966E', '#D62612'
}

# The organization of each designer on Hugging Face, by the name of its logo file
$publishers = @{
    google = 'google'; meta = 'meta-llama'; alibaba = 'Qwen'; mistral = 'mistralai'; microsoft = 'microsoft'; ibm = 'ibm-granite'
    openai = 'openai'; zai = 'zai-org'; moonshot = 'moonshotai'; huggingface = 'HuggingFaceTB'; deepseek = 'deepseek-ai'
    nvidia = 'nvidia'; liquid = 'LiquidAI'; bytedance = 'ByteDance-Seed'; ai2 = 'allenai'; cohere = 'CohereLabs'
}

$readMachine = {
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $gpu = @(Get-CimInstance Win32_VideoController | Where-Object { $_.Name -notmatch 'Basic|Remote|Virtual|Parsec' })
    $os = Get-CimInstance Win32_OperatingSystem
    # The edition has the same number in every language; Family is the one that Microsoft also calls Home
    $edition = switch ($os.OperatingSystemSKU) {
        { $_ -in 98, 99, 100, 101 } { 'Family' }
        { $_ -in 48, 49 } { 'Pro' }
        { $_ -in 161, 162 } { 'Pro for Workstations' }
        { $_ -in 4, 27, 125, 126 } { 'Enterprise' }
        { $_ -in 121, 122 } { 'Education' }
        default { '' }  # another edition: the name given by Windows is shown as it is
    }
    $system = if ($edition -and $os.Caption -match 'Windows \d+') { "$($Matches[0]) $edition" } else { $os.Caption -replace '^Microsoft ', '' }
    $clean = { param($text) ($text -replace '\((R|TM|C)\)|\bCPU\b|@.*$|\d+-Core Processor', '' -replace '\s+', ' ').Trim() }
    # The kind of the disk that holds Windows: 3 is a hard disk, 4 is an SSD
    $disk = ''
    try {
        $storage = 'root/Microsoft/Windows/Storage'
        $number = (Get-CimInstance -Namespace $storage -ClassName MSFT_Partition -ErrorAction Stop | Where-Object { "$($_.DriveLetter):" -eq $env:SystemDrive }).DiskNumber
        $media = (Get-CimInstance -Namespace $storage -ClassName MSFT_PhysicalDisk -ErrorAction Stop | Where-Object DeviceId -eq "$number").MediaType
        $disk = switch ($media) { 3 { 'HDD' } 4 { 'SSD' } default { '' } }
    }
    catch { $disk = '' }  # unknown: the window simply says Disk
    Send 'machine' @{
        Disk = $disk
        Cpu = "$(& $clean $cpu.Name), $($cpu.NumberOfCores) cores"
        Gpu = ($gpu | ForEach-Object { & $clean $_.Name }) -join ', '
        System = $system
        Language = (Get-UICulture).EnglishName
        Country = (Get-UICulture).Name -replace '^.*-', ''
    }
}

# Reads the characteristics of a model: first from Docker, then from its public card on Docker Hub and Hugging Face
$loadDetails = {
    param($model, $installed, $publisher)

    # Windows PowerShell 5.1 misreads accents and symbols in JSON, so the bytes are decoded here
    function Get-Json($url) {
        $answer = Invoke-WebRequest $url -UseBasicParsing -TimeoutSec 20
        [Text.Encoding]::UTF8.GetString($answer.RawContentStream.ToArray()) | ConvertFrom-Json
    }
    $facts = [ordered]@{}
    if ($installed) {
        $config = (docker model inspect $model | Out-String | ConvertFrom-Json).config
        if ($config.parameters) { $facts['Parameters'] = $config.parameters }
        $context = $config.gguf."$($config.architecture).context_length"
        if ($context) { $facts['Context'] = [string]::Format([cultureinfo]::InvariantCulture, '{0:N0} tokens at most', [int]$context) }
        if ($config.quantization) { $facts['Compression'] = $config.quantization -replace '^MOSTLY_', '' }
    }
    $path, $tag = ($model -replace '^(hf\.co|huggingface\.co)/', '') -split ':', 2
    $fromHub = $model -like 'ai/*'
    $repo = $path -replace '^.*/', ''
    $links = @{ Hub = if ($fromHub) { "https://hub.docker.com/r/$path" } else { '' }; Face = '' }
    Send 'details' @{ Model = $model; Facts = $facts; Links = $links; Done = $false }

    $offline = $false
    $found = @{}
    if ($fromHub) {
        try { $card = (Get-Json "https://hub.docker.com/v2/namespaces/ai/repositories/$repo").full_description } catch { $card = ''; $offline = $true }
        foreach ($row in [regex]::Matches("$card", '(?m)^\|\s*\*\*(Cutoff date|Languages|Tool calling|Input modalities|License)\*\*\s*\|\s*(.+?)\s*\|\s*$')) {
            $value = $row.Groups[2].Value -replace '\[([^\]]+)\]\([^)]*\)', '$1'
            $value = $value.Replace([string][char]0x2705, 'Yes').Replace([string][char]0x274C, 'No') -replace '[^\x20-\x7E]', ''
            $found[$row.Groups[1].Value] = $value.Trim()
        }
        if (-not $found['Languages'] -and $card -match '(\d{2,3})\+? languages') { $found['Languages'] = "$($Matches[1]) languages" }
    }
    # Looks for the original model on Hugging Face: same family, same size, and published by its designer
    try {
        $original = $null
        if (-not $fromHub) { $original = Get-Json "https://huggingface.co/api/models/$path" }
        elseif ($publisher) {
            $family = [regex]::Match($repo, '^[a-zA-Z]+').Value
            $name = '^' + ([regex]::Escape($repo) -replace '(?<=[a-zA-Z])(?=\d)', '[-_.]?')
            $size = [regex]::Match("$tag", '(?i)(?<![\w.])E?\d+(\.\d+)?[BM](?![a-z])').Value
            $candidates = @((Get-Json "https://huggingface.co/api/models?author=$publisher&search=$family&sort=downloads&direction=-1&limit=200") |
                Where-Object { $_.id -notmatch 'GGUF|FP8|AWQ|GPTQ|MLX|int4|qat|assistant|-pt$|-base$' })
            $title = [regex]::Match("$card", '(?m)^# (.+)$').Groups[1].Value -replace '\W'  # the card often names the exact version
            $pattern = if ($size) { "$name[-_.]$([regex]::Escape($size))([-_.]|$)" } else { "$name([-_.](it|instruct|chat))?$" }
            $original = $candidates | Where-Object { ($_.id -replace '^.*/', '') -match $pattern } |
                Sort-Object { ($_.id -replace '^.*/|\W') -ne $title }, { $_.id -notmatch '(?i)-(it|instruct|chat)$' }, { $_.id.Length } | Select-Object -First 1
            if (-not $original) { $original = $candidates | Where-Object { ($_.id -replace '^.*/', '') -match "$name([-_.](it|instruct|chat))?$" } | Select-Object -First 1 }
        }
        if ($original) {
            $links.Face = "https://huggingface.co/$($original.id)"
            $license = $original.tags | Where-Object { $_ -like 'license:*' } | Select-Object -First 1
            if (-not $found['License'] -and $license) { $found['License'] = $license -replace '^license:', '' }
            $inputs = switch ($original.pipeline_tag) { 'text-generation' { 'Text' } 'image-text-to-text' { 'Text, images' } 'any-to-any' { 'Text, images, audio' } }
            if (-not $found['Input modalities'] -and $inputs) { $found['Input modalities'] = $inputs }
            $codes = @($original.tags | Where-Object { $_ -cmatch '^[a-z]{2}$' })
            if (-not $found['Languages'] -and $codes) { $found['Languages'] = ($codes | ForEach-Object { ([cultureinfo]$_).EnglishName }) -join ', ' }
        }
        elseif ($publisher) { $links.Face = "https://huggingface.co/$publisher" }
    }
    catch { $offline = $true }
    if (-not $links.Face) { $links.Face = "https://huggingface.co/models?search=$([uri]::EscapeDataString($repo))" }

    $names = [ordered]@{ 'Input modalities' = 'Understands'; 'Languages' = 'Languages'; 'Tool calling' = 'Uses tools'; 'Cutoff date' = 'Knowledge until'; 'License' = 'License' }
    foreach ($key in $names.Keys) {
        if (-not $found[$key]) { continue }
        $facts[$names[$key]] = $found[$key]
        if ($key -eq 'Languages' -and $found[$key] -notmatch '^\d') {
            $culture = Get-UICulture
            while (-not $culture.IsNeutralCulture) { $culture = $culture.Parent }
            $facts['Your language'] = if ($found[$key] -match $culture.EnglishName) { "$($culture.EnglishName) is in this list" } else { "$($culture.EnglishName) is not in this list" }
        }
    }
    # Voice, audio, video and images: from the task given on Hugging Face, then from the words of the card
    $read = @{}
    if ($original -or $card) {
        $task = "$($original.pipeline_tag)"
        $words = "$card $($found['Input modalities'])"
        $takes = '(?i)(input|understand|handl|process|recogni|accept|transcri)[^.\n]{0,80}\b'
        $hears = $task -in 'any-to-any', 'automatic-speech-recognition', 'audio-text-to-text', 'audio-to-audio' -or $words -match "$takes(audio|speech)\b"
        $sees = $task -in 'video-text-to-text', 'any-to-any' -and $words -match '(?i)\bvideo' -or $words -match "$takes(video)\b"
        $read['Voice'] = if ($task -eq 'text-to-speech') { 'Speaks' } elseif ($hears) { 'Understands' } else { 'No' }
        $read['Audio/Music'] = if ($task -eq 'text-to-audio' -or $words -match '(?i)generat\w*[^.\n]{0,40}\b(music|songs?)\b') { 'Creates' } elseif ($hears) { 'Understands' } else { 'No' }
        $read['Video'] = if ($task -in 'text-to-video', 'image-to-video') { 'Creates' } elseif ($sees) { 'Understands' } else { 'No' }
        $read['Design'] = if ($task -eq 'text-to-image' -or $repo -match '(?i)stable-diffusion|flux|sdxl') { 'Creates images' } else { 'No' }
    }
    Send 'details' @{ Model = $model; Facts = $facts; Links = $links; Done = $true; Offline = $offline; Media = $read }
}

# The icon of each characteristic
$factIcons = @{
    'Designed by' = 0xE77B; 'Parameters' = 0xE9E9; 'Context' = 0xE8F2; 'Compression' = 0xE7B8; 'Understands' = 0xE7B3; 'Languages' = 0xF2B7
    'Your language' = 0xE774; 'Uses tools' = 0xE90F; 'Knowledge until' = 0xE787; 'License' = 0xEB95
    'LLM Stats rank' = 0xE9D2; 'Last used' = 0xE823; 'This session' = 0xE916; 'In total' = 0xE9D9; 'With Claude' = 0xE753
}
# The abilities scored by LLM Stats, in the order of the window, with their icons. Text is its communication score.
$abilities = [ordered]@{ Reasoning = 0xEA80; Math = 0xE8EF; Code = 0xE943; Text = 0xE8F2; Agents = 0xE99A; Images = 0xEB9F; Tools = 0xE90F; 'Long texts' = 0xE7C3 }
# What LLM Stats does not score: what the model card says the model can hear, see or create
$media = [ordered]@{ Voice = 0xE720; 'Audio/Music' = 0xE8D6; Video = 0xE714; Design = 0xE790 }

# Reads the ranking of all models, open or not, published by LLM Stats, at most once a day. Its terms of service allow the reuse
# of this data as long as llm-stats.com is named as the source, with a link: keep both visible in the window.
$loadRanking = {
    param($file)
    $saved = $null
    if (Test-Path -LiteralPath $file) { try { $saved = [IO.File]::ReadAllText($file) | ConvertFrom-Json } catch { $saved = $null } }
    $today = [DateTime]::Now.ToString('yyyy-MM-dd')
    if (-not $saved -or $saved.Date -ne $today -or $saved.Format -ne 4) {
        try {
            $answer = Invoke-WebRequest 'https://llm-stats.com/leaderboards/llm-leaderboard' -UseBasicParsing -TimeoutSec 30
            $page = [Text.Encoding]::UTF8.GetString($answer.RawContentStream.ToArray()).Replace('\"', '"')
            $models = @(foreach ($match in [regex]::Matches($page, '\{"model_id":"[^"]+","name":[^{}]*\}')) {
                $model = $match.Value | ConvertFrom-Json
                [pscustomobject]@{
                    Id = $model.model_id; Name = $model.name; Maker = $model.organization; Parameters = $model.params; Score = $model.index_general
                    Closed = $model.license -eq 'proprietary'; PriceIn = $model.input_price; PriceOut = $model.output_price  # dollars per million tokens
                    Abilities = [pscustomobject]@{
                        Reasoning = $model.index_reasoning; Math = $model.index_math; Code = $model.index_code; Text = $model.index_communication
                        Agents = $model.index_agents; Images = $model.index_vision; Tools = $model.index_tool_calling; 'Long texts' = $model.index_long_context
                    }
                }
            })
            if ($models.Count -lt 50) { throw 'The page has changed' }
            $saved = [pscustomobject]@{ Format = 4; Date = $today; Models = $models }
            [IO.File]::WriteAllText($file, ($saved | ConvertTo-Json -Depth 4 -Compress))
        }
        catch { if (-not $saved) { throw 'The LLM Stats ranking cannot be read. Check your Internet connection, then try again.' } }  # otherwise the last one is shown, with its date
    }
    $rank = 0
    $list = @(foreach ($model in $saved.Models) {
        $rank++
        $number = if ($null -ne $model.Score) { [string]::Format([cultureinfo]::InvariantCulture, '{0:0.0}', $model.Score) } else { '' }
        $size = if ($model.Parameters -ge 1e9) { [string]::Format([cultureinfo]::InvariantCulture, '{0:#,0.#} B parameters', $model.Parameters / 1e9) } elseif ($model.Parameters) { "$([int]($model.Parameters / 1e6)) M parameters" } else { 'size not published' }
        [pscustomobject]@{
            Id = $model.Id; Title = $model.Id; Name = $model.Name; Maker = $model.Maker; Parameters = [double]$model.Parameters
            Closed = [bool]$model.Closed; Online = if ($model.Closed) { 'Visible' } else { 'Collapsed' }; PriceIn = $model.PriceIn; PriceOut = $model.PriceOut; Abilities = $model.Abilities
            Rank = if ($number) { "$rank" } else { '-' }; Score = if ($number) { $number } else { 'No score' }; Detail = "$($model.Maker), $size"
        }
    })
    Send 'ranking' @{ Date = "$($saved.Date)"; Models = $list }
}

# Finds a Docker model, such as ai/gemma3:4B, in the ranking: same family and same size
function Find-Ranked([object[]]$Ranking, [string]$Model) {
    $path, $tag = $Model -split ':', 2
    $repo = $path -replace '^.*/', '' -replace '-qat$|-GGUF$', ''
    $name = '^' + ([regex]::Escape($repo) -replace '(?<=[a-zA-Z])(?=\d)', '[-_.]?')
    $end = '([-_.](it|instruct|chat))?([-_.]v?[\d.]+)?$'
    $size = [regex]::Match("$tag", '(?i)(?<![\w.])E?\d+(\.\d+)?[BM](?![a-z])').Value
    if ($size) {
        $found = $Ranking | Where-Object { $_.Id -match "$name[-_.]$([regex]::Escape($size))$end" } | Select-Object -First 1
        if ($found) { return $found }
    }
    $found = $Ranking | Where-Object { $_.Id -match "$name([-_.](it|instruct|chat))?$" } | Select-Object -First 1
    if ($found -and $size -match '^([\d.]+)B$' -and $found.Parameters) {  # the name has no size: the number of parameters must agree
        if ([Math]::Abs($found.Parameters / 1e9 / [double]$Matches[1] - 1) -gt 0.25) { return }
    }
    return $found
}

# Searches skills.sh with its official tool, npx skills. It only searches: nothing is installed.
$findSkills = {
    param($term)
    $npx = Get-Command npx.cmd -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $npx) { throw 'npx was not found on this PC. Install Node.js, then try again.' }
    $env:DISABLE_TELEMETRY = '1'
    $output = (& $npx.Source --yes skills find $term 2>&1 | Out-String) -replace '\x1b\[[0-9;?]*[A-Za-z]', ''
    $found = @(foreach ($match in [regex]::Matches($output, '(?m)^\s*([\w.-]+/[\w.-]+)@(\S+)\s+([\d.,]+[KM]?) installs?\s*$')) {
        $source = $match.Groups[1].Value
        $skill = $match.Groups[2].Value
        [pscustomobject]@{
            Title = $skill; Detail = "From $source on GitHub"; Installs = if ($match.Groups[3].Value -eq '1') { '1 install' } else { "$($match.Groups[3].Value) installs" }
            Page = "https://skills.sh/$source/$([uri]::EscapeDataString($skill))"; Command = "npx skills add $source@$skill"
        }
    })
    if (-not $found.Count -and $output -notmatch '(?i)no skills') { throw 'The skills could not be searched. Check your Internet connection, then try again.' }
    Send 'skills' @{ Term = $term; Items = $found }
}
