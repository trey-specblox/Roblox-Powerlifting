<#
  Export-ClaudeLog.ps1
  Turns a Claude Code session transcript (.jsonl) into a readable Markdown log
  in <project>\ClaudeLogs\.

  Run automatically by the Stop hook in .claude\settings.json (session info
  arrives as JSON on stdin), or by hand:
    powershell -ExecutionPolicy Bypass -File .claude\hooks\Export-ClaudeLog.ps1 -All
  to (re)export every saved session for this project.
#>
param(
    [switch]$All,
    [string]$TranscriptPath
)

$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)

$projectDir = if ($env:CLAUDE_PROJECT_DIR) { $env:CLAUDE_PROJECT_DIR } else { Split-Path (Split-Path $PSScriptRoot -Parent) -Parent }
$logDir = Join-Path $projectDir 'ClaudeLogs'
if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir | Out-Null }

Add-Type -AssemblyName System.Web.Extensions
$json = New-Object System.Web.Script.Serialization.JavaScriptSerializer
$json.MaxJsonLength = [int]::MaxValue
$json.RecursionLimit = 1000

function Get-Field($obj, [string]$name) {
    if ($obj -is [System.Collections.Generic.IDictionary[string, object]] -and $obj.ContainsKey($name)) { return $obj[$name] }
    return $null
}

# One-line summary of a tool call, e.g. "Edit — src/server/Foo.luau"
function Format-ToolUse($block) {
    $name = Get-Field $block 'name'
    $inputObj = Get-Field $block 'input'
    $detail = $null
    foreach ($key in 'description', 'file_path', 'path', 'pattern', 'command', 'prompt', 'query', 'url') {
        $value = Get-Field $inputObj $key
        if ($value -is [string] -and $value.Trim()) { $detail = $value.Trim(); break }
    }
    if ($detail) {
        $detail = ($detail -split "`r?`n")[0]
        if ($detail.Length -gt 160) { $detail = $detail.Substring(0, 157) + '...' }
        return "> Tool: **$name** - $detail"
    }
    return "> Tool: **$name**"
}

function Export-Transcript([string]$path) {
    if (-not (Test-Path $path)) { return }
    $sessionId = [System.IO.Path]::GetFileNameWithoutExtension($path)
    $title = $null
    $firstTime = $null
    $lastSpeaker = $null
    $sb = New-Object System.Text.StringBuilder

    foreach ($line in [System.IO.File]::ReadLines($path, $utf8)) {
        # Cheap pre-filter so huge attachment lines are never parsed.
        if ($line -notmatch '^\{"(parentUuid|type)"' -or $line -notmatch '"type":"(user|assistant|custom-title)"') { continue }
        try { $rec = $json.DeserializeObject($line) } catch { continue }

        $type = Get-Field $rec 'type'
        if ($type -eq 'custom-title') { $title = Get-Field $rec 'customTitle'; continue }
        if ($type -ne 'user' -and $type -ne 'assistant') { continue }
        if ((Get-Field $rec 'isSidechain') -eq $true) { continue }   # subagent chatter
        if ((Get-Field $rec 'isMeta') -eq $true) { continue }        # injected skill/system text

        $stamp = Get-Field $rec 'timestamp'
        if (-not $firstTime -and $stamp) { $firstTime = $stamp }
        $content = Get-Field (Get-Field $rec 'message') 'content'

        if ($type -eq 'user') {
            $texts = @()
            if ($content -is [string]) { $texts += $content }
            else {
                foreach ($block in @($content)) {
                    if ((Get-Field $block 'type') -eq 'text') { $texts += (Get-Field $block 'text') }
                }
            }
            $text = (($texts | Where-Object { $_ -and $_ -notmatch '^\s*<(system-reminder|command-|local-command)' }) -join "`n`n").Trim()
            if (-not $text) { continue }

            if ((Get-Field $rec 'isCompactSummary') -eq $true) {
                [void]$sb.AppendLine("---`n`n*(Earlier part of the conversation was summarized here)*`n")
                $lastSpeaker = $null
                continue
            }
            $when = ''
            if ($stamp) { $when = ' (' + ([datetime]::Parse($stamp).ToLocalTime().ToString('yyyy-MM-dd h:mm tt')) + ')' }
            [void]$sb.AppendLine("---`n`n## You$when`n")
            [void]$sb.AppendLine($text + "`n")
            $lastSpeaker = 'user'
        }
        else {
            foreach ($block in @($content)) {
                $blockType = Get-Field $block 'type'
                $piece = $null
                if ($blockType -eq 'text') { $piece = (Get-Field $block 'text').Trim() }
                elseif ($blockType -eq 'tool_use') { $piece = Format-ToolUse $block }
                if (-not $piece) { continue }
                if ($lastSpeaker -ne 'assistant') {
                    [void]$sb.AppendLine("## Claude`n")
                    $lastSpeaker = 'assistant'
                }
                [void]$sb.AppendLine($piece + "`n")
            }
        }
    }

    if ($sb.Length -eq 0) { return }

    $date = if ($firstTime) { [datetime]::Parse($firstTime).ToLocalTime().ToString('yyyy-MM-dd') } else { (Get-Item $path).LastWriteTime.ToString('yyyy-MM-dd') }
    $shortId = $sessionId.Substring(0, [Math]::Min(8, $sessionId.Length))
    $heading = if ($title) { $title } else { "Session $shortId" }
    $header = "# $heading`n`n- Started: $date`n- Session ID: $sessionId`n- Last updated: $((Get-Date).ToString('yyyy-MM-dd h:mm tt'))`n`n"

    $outFile = Join-Path $logDir "$date`_$shortId.md"
    [System.IO.File]::WriteAllText($outFile, $header + $sb.ToString(), $utf8)
}

if ($All) {
    $transcriptDir = Join-Path $env:USERPROFILE ('.claude\projects\' + ($projectDir -replace '[^A-Za-z0-9]', '-'))
    Get-ChildItem -Path $transcriptDir -Filter '*.jsonl' | ForEach-Object { Export-Transcript $_.FullName }
    return
}

if (-not $TranscriptPath) {
    $hookInput = [Console]::In.ReadToEnd()
    if ($hookInput) { $TranscriptPath = Get-Field ($json.DeserializeObject($hookInput)) 'transcript_path' }
}
if ($TranscriptPath) { Export-Transcript $TranscriptPath }
