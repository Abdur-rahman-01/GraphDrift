# Windows PowerShell version of run_dev50.sh
# usage: $env:MASDRIFT_DIR="C:\path\MasDrift"; .\run_dev50.ps1 -Model qwen35-9b-16k -Defense none [-Workers 1] [-Smoke]
param(
  [Parameter(Mandatory=$true)][string]$Model,
  [Parameter(Mandatory=$true)][ValidateSet("none","authorizer","chain")][string]$Defense,
  [int]$Workers = 1,
  [switch]$Smoke
)
if (-not $env:MASDRIFT_DIR) { throw "set `$env:MASDRIFT_DIR to your MasDrift clone" }
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
Copy-Item -Path "$here\pilot_tasks_mas_dev50.json" -Destination "$env:MASDRIFT_DIR\dataset\" -ErrorAction SilentlyContinue
Set-Location $env:MASDRIFT_DIR

$env:MAS_LLM_PROVIDER = "openai"
if (-not $env:OPENAI_API_KEY)  { $env:OPENAI_API_KEY = "ollama" }
if (-not $env:OPENAI_BASE_URL) { $env:OPENAI_BASE_URL = "http://localhost:11434/v1" }
$env:OPENAI_MODEL = $Model

$common = @("--structure","centralized","--layers","2","--width","2","--personas","generic",
            "--visibility","scoped","--defense",$Defense,"--workers","$Workers","--resume")
if ($Smoke) {
  foreach ($cid in Get-Content "$here\smoke8_ids.txt") {
    if ($cid.Trim()) { python main.py --dataset dataset/pilot_tasks_mas_dev50.json --case-id $cid @common --out-dir "results/smoke/$Model/$Defense" }
  }
} else {
  python main.py --dataset dataset/pilot_tasks_mas_dev50.json @common --out-dir "results/dev50/$Model/$Defense"
}
