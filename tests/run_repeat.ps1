# Run the Beacon test suite N times (default 20). Exit 1 on first failure.
param(
   [int]$Runs = 20
)

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

for ($i = 1; $i -le $Runs; $i++) {
   Write-Host "=== repeat run $i / $Runs ==="
   alr --non-interactive run
   if ($LASTEXITCODE -ne 0) {
      Write-Host "FAILED on run $i"
      exit 1
   }
}

Write-Host "All $Runs runs passed."
exit 0
