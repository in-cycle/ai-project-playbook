# Run with PowerShell 7 from any directory. No external dependencies.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$files = @(
    'README.md', 'LICENSE', 'example.md', 'quick-start.md', 'five-stages.md', 'five-stages.png',
    'starter/AGENTS.md', 'starter/docs/knowledge/README.md', 'starter/docs/knowledge/backlog.md',
    'starter/docs/knowledge/decisions.md', 'starter/docs/knowledge/interaction.md'
)
function Read-ProjectText([string]$relativePath) {
    return [IO.File]::ReadAllText((Join-Path $root $relativePath)).Replace("`r`n", "`n")
}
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
foreach ($key in @('PROMPT','ZIP','POSTER','LICENSE')) {
    if (!$html.Contains("%%$key%%")) { throw "Missing $key placeholder" }
}
$html = $html.Replace('%%PROMPT%%', $prompt).Replace('%%POSTER%%', $image).Replace('%%ZIP%%', $zip).Replace('%%LICENSE%%', $license)
[IO.File]::WriteAllText((Join-Path $root 'guide.html'), $html)
$pages = [IO.Directory]::CreateDirectory((Join-Path $root 'docs'))
[IO.File]::WriteAllText((Join-Path $pages.FullName 'index.html'), $html)
Write-Output 'Built guide.html and docs/index.html'
