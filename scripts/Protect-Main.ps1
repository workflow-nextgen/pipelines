<#
.SYNOPSIS
  Activa la regla "protect-main" en un repo de GitHub.
.EXAMPLE
  .\Protect-Main.ps1 -Repo Workflow-NextGen/mi-proyecto
  .\Protect-Main.ps1 -Repo Workflow-NextGen/pipelines -Prefix self-test
#>
param(
  [Parameter(Mandatory)][string]$Repo,          # owner/nombre
  [string]$Prefix = "ci",                       # prefijo de los checks: "ci / lint-pep8"
  [string[]]$Jobs = @("lint-pep8","sast-bandit","unit-tests"),
  [int]$Approvals = 0                           # 0 = puedes mergear tus propios PR
)

$ErrorActionPreference = "Stop"

# Localiza gh aunque no este en el PATH
$gh = (Get-Command gh -ErrorAction SilentlyContinue).Source
if (-not $gh) { $gh = "C:\Program Files\GitHub CLI\gh.exe" }
if (-not (Test-Path $gh)) { throw "No encuentro gh. Instalalo con: winget install GitHub.cli" }

# Evita duplicar la regla si ya existe
$existing = & $gh api "repos/$Repo/rulesets" | ConvertFrom-Json
if ($existing | Where-Object { $_.name -eq "protect-main" }) {
  Write-Host "[$Repo] ya tiene 'protect-main'. No hago nada." -ForegroundColor Yellow
  return
}

# Un objeto por check obligatorio, con el formato "<prefijo> / <job>"
$checks = ($Jobs | ForEach-Object { "{ `"context`": `"$Prefix / $_`" }" }) -join ","

$body = @"
{
  "name": "protect-main",
  "target": "branch",
  "enforcement": "active",
  "bypass_actors": [],
  "conditions": { "ref_name": { "include": ["refs/heads/main"], "exclude": [] } },
  "rules": [
    { "type": "deletion" },
    { "type": "non_fast_forward" },
    { "type": "pull_request", "parameters": {
        "required_approving_review_count": $Approvals,
        "dismiss_stale_reviews_on_push": false,
        "require_code_owner_review": false,
        "require_last_push_approval": false,
        "required_review_thread_resolution": false } },
    { "type": "required_status_checks", "parameters": {
        "strict_required_status_checks_policy": true,
        "required_status_checks": [ $checks ] } }
  ]
}
"@

# JSON en un fichero UTF-8 sin BOM (PowerShell 5.1 rompe el JSON si se envia por pipe)
$tmp = Join-Path $env:TEMP "ruleset-$([guid]::NewGuid().ToString('N')).json"
[System.IO.File]::WriteAllText($tmp, $body, (New-Object System.Text.UTF8Encoding($false)))

try {
  & $gh api -X POST "repos/$Repo/rulesets" --input $tmp | Out-Null
  Write-Host "[$Repo] protect-main activada. Checks: $($Jobs | ForEach-Object { "$Prefix / $_" })" -ForegroundColor Green
}
finally {
  Remove-Item $tmp -ErrorAction SilentlyContinue
}
