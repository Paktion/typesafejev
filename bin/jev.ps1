<#
  jev - tiny CLI for TypeSafe's Jev (System One API).
  Home:  $env:TYPESAFE_HOME  (default: the folder that contains bin)
  Key:   $env:TYPESAFE_API_KEY, else TYPESAFE_HOME\.env

  jev models                         List models/aliases on this account (free, verifies the key)
  jev ask <request.json | ->         POST a full System One request body (file or stdin)
  jev noul "<question>" [-s "<state>" | -f <state-file>]   Quick yes/no probability
  jev key                            Show where the key is loaded from (masked)
  jev docs [term]                    Local docs path, or grep the local docs for a term
  jev sync-docs                      Re-download the docs mirror from docs.typesafe.ai
  Flags (ask/noul): --long-context   Sends TypeSafe-Danger-Zone-Long-Context: true (262k ctx)
                    --model <id>     Override model (default $env:TYPESAFE_DEFAULT_MODEL or jev-latest)
#>
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$TsHome = if ($env:TYPESAFE_HOME) { $env:TYPESAFE_HOME } else { Split-Path -Parent $PSScriptRoot }
$Base   = if ($env:TYPESAFE_BASE_URL) { $env:TYPESAFE_BASE_URL.TrimEnd('/') } else { 'https://api.typesafe.ai' }
$Model  = if ($env:TYPESAFE_DEFAULT_MODEL) { $env:TYPESAFE_DEFAULT_MODEL } else { 'jev-latest' }

function Get-JevKey {
  if ($env:TYPESAFE_API_KEY) { return @($env:TYPESAFE_API_KEY, 'env:TYPESAFE_API_KEY') }
  $f = Join-Path $TsHome '.env'
  if (Test-Path $f) {
    foreach ($line in Get-Content $f) {
      $l = $line.Trim()
      if ($l -match '^TYPESAFE_API_KEY\s*=\s*"?([^"]+)"?$') { return @($Matches[1], $f) }
      if ($l -match '^apikey_') { return @($l, $f) }
    }
  }
  throw "No TypeSafe key: set TYPESAFE_API_KEY or put TYPESAFE_API_KEY=... in $f"
}

function Invoke-Jev([string]$Method, [string]$Path, [string]$Body, [bool]$Long) {
  $key = (Get-JevKey)[0]
  $headers = @{ Authorization = "Bearer $key" }
  if ($Long) { $headers['TypeSafe-Danger-Zone-Long-Context'] = 'true' }
  $p = @{ Uri = "$Base$Path"; Method = $Method; Headers = $headers; UseBasicParsing = $true }
  if ($Body) { $p.Body = [Text.Encoding]::UTF8.GetBytes($Body); $p.ContentType = 'application/json; charset=utf-8' }
  try {
    $r = Invoke-WebRequest @p
    $reader = New-Object IO.StreamReader($r.RawContentStream, [Text.Encoding]::UTF8)
    $reader.ReadToEnd()
  } catch {
    $code = $null; try { $code = [int]$_.Exception.Response.StatusCode } catch {}
    $msg = if ($_.ErrorDetails.Message) { $_.ErrorDetails.Message } else { $_.Exception.Message }
    [Console]::Error.WriteLine("jev: HTTP $code $msg")
    exit 1
  }
}

# Split flags from positional args
$long = $false; $state = $null; $stateFile = $null; $pos = @()
for ($i = 0; $i -lt $args.Count; $i++) {
  switch -Exact ($args[$i]) {
    '--long-context' { $long = $true }
    '--model'        { $Model = $args[++$i] }
    '-s'             { $state = $args[++$i] }
    '--state'        { $state = $args[++$i] }
    '-f'             { $stateFile = $args[++$i] }
    '--state-file'   { $stateFile = $args[++$i] }
    default          { $pos += $args[$i] }
  }
}
$cmd = if ($pos.Count) { $pos[0] } else { 'help' }

switch ($cmd) {
  'models' { Invoke-Jev 'GET' '/v1/models' $null $false }

  'ask' {
    $src = if ($pos.Count -gt 1) { $pos[1] } else { '-' }
    $body = if ($src -eq '-') { [Console]::In.ReadToEnd() } else { [IO.File]::ReadAllText((Resolve-Path $src)) }
    $obj = $body | ConvertFrom-Json
    if (-not $obj.PSObject.Properties['model']) {
      $idx = $body.IndexOf('{'); $body = $body.Substring(0, $idx + 1) + "`"model`":`"$Model`"," + $body.Substring($idx + 1)
    }
    Invoke-Jev 'POST' '/v1/systemone' $body $long
  }

  'noul' {
    if ($pos.Count -lt 2) { throw 'usage: jev noul "<question>" [-s "<state>" | -f <file>]' }
    if ($stateFile) { $state = [IO.File]::ReadAllText((Resolve-Path $stateFile)) }
    if ($null -eq $state) { $state = '' }
    $req = [ordered]@{ model = $Model; state = $state; questions = @{ q = @{ type = 'noul'; instructions = $pos[1] } } }
    Invoke-Jev 'POST' '/v1/systemone' ($req | ConvertTo-Json -Depth 20 -Compress) $long
  }

  'key' {
    $k = Get-JevKey
    "source: $($k[1])"
    "key:    $($k[0].Substring(0, 10))...$($k[0].Substring($k[0].Length - 4)) (length $($k[0].Length))"
  }

  'docs' {
    $d = Join-Path $TsHome 'docs'
    if ($pos.Count -gt 1) {
      Get-ChildItem $d -Recurse -Filter *.md | Select-String -SimpleMatch $pos[1] -List | ForEach-Object { $_.Path.Substring($d.Length + 1) }
    } else { $d }
  }

  'sync-docs' {
    $d = Join-Path $TsHome 'docs'
    New-Item -ItemType Directory -Force $d | Out-Null
    Invoke-WebRequest 'https://docs.typesafe.ai/llms.txt' -OutFile "$d\llms.txt" -UseBasicParsing
    Invoke-WebRequest 'https://api.typesafe.ai/openapi.json' -OutFile "$d\openapi.json" -UseBasicParsing
    Invoke-WebRequest 'https://raw.githubusercontent.com/typesafe-ai/skills/main/skills/typesafe-ai/SKILL.md' -OutFile "$d\official-SKILL.md" -UseBasicParsing
    $urls = Select-String -Path "$d\llms.txt" -Pattern 'https://docs\.typesafe\.ai/[^)\s]+\.md' -AllMatches | ForEach-Object { $_.Matches.Value } | Sort-Object -Unique
    $n = 0
    foreach ($u in $urls) {
      $rel = $u.Substring('https://docs.typesafe.ai/'.Length) -replace '/', '\'
      $out = Join-Path $d $rel
      New-Item -ItemType Directory -Force (Split-Path $out) | Out-Null
      try { Invoke-WebRequest $u -OutFile $out -UseBasicParsing; $n++ } catch { [Console]::Error.WriteLine("failed: $u") }
    }
    "synced $n of $($urls.Count) pages into $d"
  }

  default {
    (Get-Content $PSCommandPath -TotalCount 15 | Select-Object -Skip 1 | Select-Object -SkipLast 1) -join "`n"
  }
}
