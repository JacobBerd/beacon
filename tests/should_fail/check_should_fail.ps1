# Compile each should_fail case; require failure + expected substring.
$ErrorActionPreference = "Continue"
$here = $PSScriptRoot
Set-Location (Join-Path $here "..")

$expected = @{}
Get-Content (Join-Path $here "expected_errors.txt") | ForEach-Object {
   if ($_ -match '^\s*#' -or $_ -match '^\s*$') { return }
   $parts = $_ -split '\|', 2
   $expected[$parts[0].Trim()] = $parts[1].Trim()
}

$failed = 0
foreach ($adb in ($expected.Keys | Sort-Object)) {
   $base = [IO.Path]::GetFileNameWithoutExtension($adb)
   Write-Host "Checking $adb ..."
   $out = & alr --non-interactive exec -- `
      gprbuild -P should_fail/should_fail.gpr "-XSF_MAIN=$base" 2>&1 |
      Out-String
   if ($LASTEXITCODE -eq 0) {
      Write-Host "FAIL: $adb compiled successfully (should not)"
      $failed++
      continue
   }
   $needle = $expected[$adb]
   if ($out -notmatch [regex]::Escape($needle)) {
      Write-Host "FAIL: $adb missing expected text '$needle'"
      Write-Host $out
      $failed++
      continue
   }
   Write-Host "PASS: $adb"
}

if ($failed -ne 0) {
   Write-Host "$failed case(s) failed"
   exit 1
}
Write-Host "All should_fail cases passed."
exit 0
