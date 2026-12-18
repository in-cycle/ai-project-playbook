# Run with PowerShell 7 from any directory. No external dependencies.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$files = @(
    'README.md', 'LICENSE', 'example.md', 'assessment.md', 'quick-start.md', 'five-stages.md', 'five-stages.png',
    'starter/AGENTS.md', 'starter/docs/knowledge/README.md', 'starter/docs/knowledge/backlog.md',
    'starter/docs/knowledge/decisions.md', 'starter/docs/knowledge/interaction.md'
)
function Read-ProjectText([string]$relativePath) {
    return [IO.File]::ReadAllText((Join-Path $root $relativePath)).Replace("`r`n", "`n")
}
# The offline guide and the article use the same criteria, limits and examples.
$assessment = Read-ProjectText 'assessment.md'
function Read-AssessmentTable([string]$heading, [int]$count, [int]$columns) {
    $section = ($assessment -split "(?m)^## $heading")[1] -split '(?m)^## ' | Select-Object -First 1
    $rows = @(($section -split "`n") | Where-Object { $_.StartsWith('| ') } | Select-Object -Skip 2)
    if ($rows.Count -ne $count) { throw "Expected $count rows in $heading" }
    foreach ($row in $rows) {
        $cells = $row.Trim('|').Split('|').Trim()
        if ($cells.Length -ne $columns) { throw "Unexpected columns in $heading" }
        Write-Output -NoEnumerate $cells
    }
}
$assessmentData = [ordered]@{
    stages = @(Read-AssessmentTable '五个阶段' 5 4)
    skills = @(Read-AssessmentTable '用八项证据' 8 3)
    probes = @(Read-AssessmentTable '五种值得试的追问' 5 3)
}
$skillNames = $assessmentData.skills | ForEach-Object { $_[0] }
$requirements = $assessmentData.stages | ForEach-Object { $_[1] -split '、' }
if (Compare-Object $skillNames $requirements) { throw 'Stage requirements must match the eight skills' }
$weight = $assessmentData.skills | ForEach-Object { [int]($_[1].TrimEnd('%')) } | Measure-Object -Sum
if ($weight.Sum -ne 100) { throw 'Skill weights must total 100' }
$json = ConvertTo-Json -InputObject $assessmentData -Depth 5 -Compress -EscapeHandling EscapeHtml
$promptMatch = [regex]::Match((Read-ProjectText 'quick-start.md'), '(?s)```text\n(.+?)\n```')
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
foreach ($key in @('PROMPT','ZIP','POSTER','LICENSE','ASSESSMENT')) {
    if (!$html.Contains("%%$key%%")) { throw "Missing $key placeholder" }
}
$html = $html.Replace('%%ASSESSMENT%%', $json).Replace('%%PROMPT%%', $prompt).Replace('%%POSTER%%', $image).Replace('%%ZIP%%', $zip).Replace('%%LICENSE%%', $license)
[IO.File]::WriteAllText((Join-Path $root 'guide.html'), $html)
$pages = [IO.Directory]::CreateDirectory((Join-Path $root 'docs'))
[IO.File]::WriteAllText((Join-Path $pages.FullName 'index.html'), $html)
Write-Output 'Built guide.html and docs/index.html'
