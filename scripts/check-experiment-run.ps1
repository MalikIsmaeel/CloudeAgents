param(
  [Parameter(Mandatory=$true)][string]$Task,
  [Parameter(Mandatory=$true)][ValidateSet('baseline','agentic')][string]$Mode
)

$ErrorActionPreference = 'Stop'
$metrics = Join-Path (Split-Path -Parent $PSScriptRoot) '.ai-work\metrics.csv'
try {
  $rows = @(Import-Csv -LiteralPath $metrics)
  $duplicate = $rows | Where-Object { $_.task -eq $Task -and $_.mode -eq $Mode }
  if ($duplicate) {
    Write-Error "A result already exists for $Task in $Mode mode."
    exit 1
  }
  exit 0
} catch {
  Write-Error "Cannot safely inspect metrics.csv: $($_.Exception.Message)"
  exit 1
}
