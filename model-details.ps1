# What the window knows about this PC and about each model: hardware, model card, and a short test of five skills.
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
    Send 'details' @{ Model = $model; Facts = $facts; Links = $links; Done = $true; Offline = $offline }
}

# The icon of each characteristic
$factIcons = @{
    'Designed by' = 0xE77B; 'Parameters' = 0xE9E9; 'Context' = 0xE8F2; 'Compression' = 0xE7B8; 'Understands' = 0xE7B3; 'Languages' = 0xF2B7
    'Your language' = 0xE774; 'Uses tools' = 0xE90F; 'Knowledge until' = 0xE787; 'License' = 0xEB95
    'LLM Stats rank' = 0xE9D2; 'Last used' = 0xE823; 'This session' = 0xE916; 'In total' = 0xE9D9; 'With Claude' = 0xE753
}
# The skills, in the order of the window, with their icons
$skills = [ordered]@{ Writing = 0xE70F; Code = 0xE943; Translation = 0xF2B7; Classification = 0xE8EC; Summary = 0xE7C3 }

# Short questions whose answers can be checked without a person. Must: every pattern is found. Not: never found.
# Most and Exactly count words, Lines counts lines.
$questions = @(
    @{ Skill = 'Writing'; Label = 'customer email'; Must = 'Martin', 'refund', 'order|deliver'; Most = 130
        Ask = 'Write a polite email of two or three sentences to a customer named Martin whose order is late. Offer a refund.' }
    @{ Skill = 'Writing'; Label = 'short description'; Must = 'sun|sky|light|horizon|day'; Not = '\bred\b'; Most = 20
        Ask = 'Write one sentence of at most 20 words that describes a sunset, without using the word red. Reply with the sentence only.' }
    @{ Skill = 'Writing'; Label = 'slogan of five words'; Must = '\w'; Exactly = 5
        Ask = 'Write a slogan for a bicycle shop in exactly five words. Reply with the slogan only.' }
    @{ Skill = 'Writing'; Label = 'correction'; Must = "(doesn.t|does not) have any idea|has no idea", 'where (those|the|these|her|his|their) books are'; Most = 20
        Ask = 'Correct the mistakes in this sentence and reply with the corrected sentence only: She dont have no idea where them books is.' }

    @{ Skill = 'Writing'; Label = 'words that start with S'; Must = '(?i)^\W*(s[\w''-]*\W+){4,}s[\w''-]*\W*$'
        Ask = 'Write a sentence of at least five words in which every word starts with the letter S. Reply with the sentence only.' }

    @{ Skill = 'Code'; Label = 'Python function'; Must = 'def is_even\(', '%\s*2\s*==\s*0|&\s*1|not\s+\w+\s*%\s*2'
        Ask = 'Write a Python function named is_even that returns True when the number n is even. Reply with the code only.' }
    @{ Skill = 'Code'; Label = 'reading Python'; Must = '^\W*4\W+3\W*$'
        Ask = 'What does this Python code print? Reply with the output only: x = [1, 2, 3]; y = x; y.append(4); print(len(x), x[-2])' }
    @{ Skill = 'Code'; Label = 'reading JavaScript'; Must = '^\W*1\W+10\W+9\W*$'
        Ask = 'What does this JavaScript code print? Reply with the output only: console.log([10, 9, 1].sort())' }
    @{ Skill = 'Code'; Label = 'SQL query'; Must = 'select\s+(\w+\.)?name\s+from\s+customers', 'where\s+(\w+\.)?age\s*>\s*30'
        Ask = 'Write an SQL query that returns the name of the customers older than 30, from the table customers with the columns name and age. Reply with the query only.' }
    @{ Skill = 'Code'; Label = 'fixing an error'; Must = 'str\(5\)|f["'']Total: \{|Total:["'']\s*,\s*5|["'']Total: 5["'']'
        Ask = 'This Python line fails: print("Total: " + 5). Reply only with a corrected line that prints Total: 5' }

    @{ Skill = 'Translation'; Label = 'train, into French'; Must = 'train', 'demain', '(huit|8) ?h', 'part'; Most = 20
        Ask = 'Translate into French. Reply with the translation only: The train leaves at eight tomorrow morning.' }
    @{ Skill = 'Translation'; Label = 'French idiom, into English'; Must = 'rain|pour|bucket', 'morning'; Not = 'rope|cord|string'; Most = 20
        Ask = 'Translate into natural English. Reply with the translation only: Il pleut des cordes depuis ce matin.' }
    @{ Skill = 'Translation'; Label = 'invoice, into French'; Must = 'facture', 'avant', 'vendredi', 'envoyer|transmettre|adresser|faire parvenir'; Most = 25
        Ask = 'Translate into French. Reply with the translation only: Could you please send me the invoice before Friday?' }
    @{ Skill = 'Translation'; Label = 'umbrella, into English'; Must = 'lost', 'umbrella', 'bus', 'yesterday evening|last night|yesterday night'; Most = 20
        Ask = 'Translate into English. Reply with the translation only: J''ai perdu mon parapluie dans le bus hier soir.' }

    @{ Skill = 'Translation'; Label = 'English idiom, into French'; Must = 'bras|yeux de la t|peau des fesses|fortune'; Not = 'jambe|pied'; Most = 20
        Ask = 'Translate into natural French. Reply with the translation only: This car costs an arm and a leg.' }

    @{ Skill = 'Classification'; Label = 'ironic review'; Must = '^\W*negative\W*$'
        Ask = 'Is this review positive, negative or neutral? Reply with one word. Review: Great, another update that deletes all my photos. Well done.' }
    @{ Skill = 'Classification'; Label = 'spam'; Must = '^\W*spam\W*$'
        Ask = 'Is this message spam or normal? Reply with one word. Message: You won a prize! Click here in the next ten minutes to claim it.' }
    @{ Skill = 'Classification'; Label = 'news topic'; Must = '^\W*finance\W*$'
        Ask = 'Choose the topic of this sentence: sport, finance, health or travel. Reply with one word. Sentence: The central bank raised interest rates again.' }
    @{ Skill = 'Classification'; Label = 'neutral review'; Must = '^\W*neutral\W*$'
        Ask = 'Is this review positive, negative or neutral? Reply with one word. Review: The package arrived on Tuesday.' }

    @{ Skill = 'Classification'; Label = 'counting a category'; Must = '^\W*(3|three)\W*$'
        Ask = 'How many of these words are animals? Reply with the number only: salmon, oak, sparrow, granite, tulip, bat, kettle.' }

    @{ Skill = 'Summary'; Label = 'meeting in 12 words'; Must = 'Thursday', 'meeting'; Most = 12
        Ask = 'Summarize in one sentence of at most 12 words: The meeting planned for Monday has been moved to Thursday at 3 pm because the director is travelling. It will take place in the same room. Please bring the budget report.' }
    @{ Skill = 'Summary'; Label = 'sales in one sentence'; Must = '12|twelve', 'online'; Most = 30
        Ask = 'Summarize in one sentence of at most 30 words: Sales rose by 12 percent in spring, mostly thanks to the online shop. Sales in the stores stayed stable. The company plans to hire ten people this autumn.' }
    @{ Skill = 'Summary'; Label = 'short title'; Must = 'bridge'; Most = 6
        Ask = 'Give this text a title of at most six words. Reply with the title only: The old stone bridge of the village was closed on Friday after engineers found cracks. It will be repaired before winter.' }
    @{ Skill = 'Summary'; Label = 'corrected information'; Must = '\b25\b|twenty-five', 'May 3|3 May|May 3rd|3rd of May'; Not = '\b40\b|forty'; Most = 20
        Ask = 'Summarize the correct information in one sentence of at most 20 words: We announced 40 seats for the workshop. That was a mistake, the room has 25 seats. Registration closes on May 3.' }
    @{ Skill = 'Summary'; Label = 'three key points'; Must = 'reopen', 'ticket|free|under 12|child', 'renovat|new|garden'; Lines = 3
        Ask = 'Reply with exactly three short lines, one key point per line, and nothing else: The museum reopens on Monday after two years of renovation. Tickets are free for children under 12. A garden has been added behind the main building.' }
)

# Asks every question to the model on this PC and checks the answers
$testModel = {
    param($model, $questions)
    $scores = @{}
    $speeds = @()
    $number = 0
    foreach ($question in $questions) {
        if ($sync.StopTest) { Send 'tested' $null; return }
        $number++
        Send 'testing' "Testing ${model}: $($question.Skill.ToLower()), question $number of $($questions.Count)"
        $body = @{ model = $model; messages = @(@{ role = 'user'; content = $question.Ask }); temperature = 0; max_tokens = 1500 } | ConvertTo-Json -Depth 5 -Compress
        $text = ''
        try {
            $answer = Invoke-WebRequest 'http://localhost:12434/engines/v1/chat/completions' -Method Post -ContentType 'application/json' -Body $body -UseBasicParsing -TimeoutSec 300
            $reply = [Text.Encoding]::UTF8.GetString($answer.RawContentStream.ToArray()) | ConvertFrom-Json
            $text = ("$($reply.choices[0].message.content)" -replace '(?s)<think>.*?</think>', '').Trim()
            if ($reply.usage) { Send 'usage' @{ Model = $model; In = [long]$reply.usage.prompt_tokens; Out = [long]$reply.usage.completion_tokens } }
            if ($reply.timings.predicted_n -ge 10) { $speeds += [double]$reply.timings.predicted_per_second }
        }
        catch {
            $cause = $_.Exception
            $late = $cause.Status -eq 'Timeout' -or $cause -is [TimeoutException] -or $cause -is [OperationCanceledException]  # too slow: counts as missed
            if (-not $late) { throw 'The model cannot be reached. Check that Docker Desktop is open, with host-side TCP support turned on in its settings, under AI.' }
        }
        $words = [regex]::Matches($text, "[\w'$([char]0x2019)-]+").Count
        $passed = $text -ne ''
        foreach ($pattern in $question.Must) { if ($text -notmatch $pattern) { $passed = $false } }
        if ($question.Not -and $text -match $question.Not) { $passed = $false }
        if ($question.Most -and $words -gt $question.Most) { $passed = $false }
        if ($question.Exactly -and $words -ne $question.Exactly) { $passed = $false }
        if ($question.Lines -and @($text -split "`n" | Where-Object { $_.Trim() }).Count -ne $question.Lines) { $passed = $false }
        if (-not $scores[$question.Skill]) { $scores[$question.Skill] = @{ Passed = 0; Total = 0; Missed = @() } }
        $score = $scores[$question.Skill]
        $score.Total++
        if ($passed) { $score.Passed++ } else { $score.Missed += $question.Label }
        if ($sync.Trace) { Send 'trace' "$passed | $($question.Label) | $text" }
    }
    $speed = if ($speeds) { ($speeds | Measure-Object -Average).Average } else { 0 }
    Send 'tested' @{ Model = $model; Date = [DateTime]::Now.ToString('yyyy-MM-dd'); Speed = [Math]::Round($speed, 1); Skills = $scores }
}

# Reads the ranking of all models, open or not, published by LLM Stats, at most once a day. Its terms of service allow the reuse
# of this data as long as llm-stats.com is named as the source, with a link: keep both visible in the window.
$loadRanking = {
    param($file)
    $saved = $null
    if (Test-Path -LiteralPath $file) { try { $saved = [IO.File]::ReadAllText($file) | ConvertFrom-Json } catch { $saved = $null } }
    $today = [DateTime]::Now.ToString('yyyy-MM-dd')
    if (-not $saved -or $saved.Date -ne $today -or $saved.Format -ne 2) {
        try {
            $answer = Invoke-WebRequest 'https://llm-stats.com/leaderboards/llm-leaderboard' -UseBasicParsing -TimeoutSec 30
            $page = [Text.Encoding]::UTF8.GetString($answer.RawContentStream.ToArray()).Replace('\"', '"')
            $models = @(foreach ($match in [regex]::Matches($page, '\{"model_id":"[^"]+","name":[^{}]*\}')) {
                $model = $match.Value | ConvertFrom-Json
                [pscustomobject]@{
                    Id = $model.model_id; Name = $model.name; Maker = $model.organization; Parameters = $model.params; Score = $model.index_general
                    Closed = $model.license -eq 'proprietary'; PriceIn = $model.input_price; PriceOut = $model.output_price  # dollars per million tokens
                }
            })
            if ($models.Count -lt 50) { throw 'The page has changed' }
            $saved = [pscustomobject]@{ Format = 2; Date = $today; Models = $models }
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
            Closed = [bool]$model.Closed; Online = if ($model.Closed) { 'Visible' } else { 'Collapsed' }; PriceIn = $model.PriceIn; PriceOut = $model.PriceOut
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
