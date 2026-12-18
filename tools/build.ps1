# Run with PowerShell 7 from any directory. No external dependencies.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$files = @(
    'README.md', 'LICENSE', 'example.md', 'assessment.md', 'collaboration.md', 'self-review.md', 'quick-start.md', 'five-stages.md', 'five-stages.png',
    'starter/AGENTS.md', 'starter/docs/knowledge/README.md', 'starter/docs/knowledge/backlog.md',
    'starter/docs/knowledge/decisions.md', 'starter/docs/knowledge/interaction.md'
)
function Read-ProjectText([string]$relativePath) {
    return [IO.File]::ReadAllText((Join-Path $root $relativePath)).Replace("`r`n", "`n")
}
# The offline guide and the article use the same criteria, limits and examples.
$assessment = Read-ProjectText 'assessment.md'
function Read-GuideTable([string]$source, [string]$heading, [int]$count, [int]$columns) {
    $section = ($source -split "(?m)^## $heading")[1] -split '(?m)^## ' | Select-Object -First 1
    $rows = @(($section -split "`n") | Where-Object { $_.StartsWith('| ') } | Select-Object -Skip 2)
    if ($rows.Count -ne $count) { throw "Expected $count rows in $heading" }
    foreach ($row in $rows) {
        $cells = $row.Trim('|').Split('|').Trim()
        if ($cells.Length -ne $columns) { throw "Unexpected columns in $heading" }
        Write-Output -NoEnumerate $cells
    }
}
$assessmentData = [ordered]@{
    stages = @(Read-GuideTable $assessment '五个阶段' 5 4)
    skills = @(Read-GuideTable $assessment '用八项证据' 8 3)
    probes = @(Read-GuideTable $assessment '五种值得试的追问' 5 3)
}
$review = @(Read-GuideTable (Read-ProjectText 'self-review.md') '方案提出前的七问' 7 3)
$quiz = Read-ProjectText 'collaboration.md'
$quizData = [ordered]@{
    scenarios = @(Read-GuideTable $quiz '三个场景' 3 6)
    modes = @(Read-GuideTable $quiz '如何读结果' 6 3)
}
for ($i = 0; $i -lt 5; $i++) {
    if (!$assessmentData.stages[$i][0].EndsWith($quizData.modes[$i][0])) { throw "Check quiz stage $i" }
}
$rule = [regex]::Match((Read-ProjectText 'starter/AGENTS.md'), '(?ms)^## 提出方案前先自审\n.*?(?=^## |\z)').Value.Trim()
$setup = Read-ProjectText 'quick-start.md'
for ($i = 0; $i -lt $review.Count; $i++) {
    $label, $question, $example = $review[$i]
    if (!$rule.Contains("$($i + 1). **$label**　$question") -or !$setup.Contains($question) -or !$example) {
        throw "Check self-review question $($i + 1) in self-review.md, starter/AGENTS.md and quick-start.md"
    }
}
$reviewJson = ConvertTo-Json -InputObject $review -Depth 3 -Compress -EscapeHandling EscapeHtml
$skillNames = $assessmentData.skills | ForEach-Object { $_[0] }
$requirements = $assessmentData.stages | ForEach-Object { $_[1] -split '、' }
if (Compare-Object $skillNames $requirements) { throw 'Stage requirements must match the eight skills' }
$weight = $assessmentData.skills | ForEach-Object { [int]($_[1].TrimEnd('%')) } | Measure-Object -Sum
if ($weight.Sum -ne 100) { throw 'Skill weights must total 100' }
$json = ConvertTo-Json -InputObject $assessmentData -Depth 5 -Compress -EscapeHandling EscapeHtml
$promptMatch = [regex]::Match($setup, '(?s)```text\n(.+?)\n```')
if (!$promptMatch.Success) { throw 'No text block in quick-start.md' }
$prompt = [Net.WebUtility]::HtmlEncode($promptMatch.Groups[1].Value)
$license = [Net.WebUtility]::HtmlEncode((Read-ProjectText 'LICENSE'))
$image = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Join-Path $root 'five-stages.png')))
$memory = [IO.MemoryStream]::new()
try {
    $archive = [IO.Compression.ZipArchive]::new($memory, 'Create', $true)
    try {
        foreach ($file in $files) {
            $entry = $archive.CreateEntry("ai-project-playbook/$file")
            $entry.LastWriteTime = [DateTimeOffset]::new(2026, 1, 1, 0, 0, 0, [TimeSpan]::Zero)
            $out = $entry.Open()
            try {
                if ($file.EndsWith('.png')) {
                    $bytes = [IO.File]::ReadAllBytes((Join-Path $root $file))
                } else {
                    $text = Read-ProjectText $file
                    if ($file -eq 'README.md') {
                        $text = [regex]::Replace($text, '(?s)<!-- repo-only -->.*?<!-- /repo-only -->\n*', '')
                    }
                    $bytes = [Text.Encoding]::UTF8.GetBytes($text)
                }
                $out.Write($bytes, 0, $bytes.Length)
            } finally { $out.Dispose() }
        }
    } finally { $archive.Dispose() }
    $zip = [Convert]::ToBase64String($memory.ToArray())
} finally { $memory.Dispose() }

$html = Read-ProjectText 'tools/guide.template.html'
foreach ($key in @('PROMPT','ZIP','POSTER','LICENSE','ASSESSMENT','REVIEW','RULE','QUIZ')) {
    if (!$html.Contains("%%$key%%")) { throw "Missing $key placeholder" }
}
$html = $html.Replace('%%QUIZ%%', (ConvertTo-Json -InputObject $quizData -Depth 5 -Compress -EscapeHandling EscapeHtml))
$html = $html.Replace('%%REVIEW%%', $reviewJson).Replace('%%RULE%%', [Net.WebUtility]::HtmlEncode($rule))
$html = $html.Replace('%%ASSESSMENT%%', $json).Replace('%%PROMPT%%', $prompt).Replace('%%POSTER%%', $image).Replace('%%ZIP%%', $zip).Replace('%%LICENSE%%', $license)
[IO.File]::WriteAllText((Join-Path $root 'guide.html'), $html)
$pages = [IO.Directory]::CreateDirectory((Join-Path $root 'docs'))
# Keep the public site's verification tag out of the portable guide and starter kit.
$verification = '<meta name="google-site-verification" content="0TpgiUwsYyvt5ZH1to2mGDwG7CP5A9rlmcRdo7G4jN0" />'
$online = $html.Replace('<head>', "<head>`n$verification")
$head = [regex]::Match($online, '(?s)<head>(.*?)</head>\s*<body>')
if (!$head.Success -or ($verification -and !$head.Groups[1].Value.Contains($verification))) {
    throw 'The published page must have an explicit head containing the configured verification tag.'
}
[IO.File]::WriteAllText((Join-Path $pages.FullName 'index.html'), $online)
Write-Output 'Built guide.html and docs/index.html'
