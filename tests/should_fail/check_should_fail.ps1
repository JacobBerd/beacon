# Compile each should_fail case; require failure + every expected needle.
$ErrorActionPreference = "Continue"
$here = $PSScriptRoot
Set-Location (Join-Path $here "..")

$expected = @{}
Get-Content (Join-Path $here "expected_errors.txt") | ForEach-Object {
   if ($_ -match '^\s*#' -or $_ -match '^\s*$') { return }
   $parts = $_ -split '\|'
   $expected[$parts[0].Trim()] = @($parts[1..($parts.Count - 1)])
}

$failed = 0
foreach ($adb in ($expected.Keys | Sort-Object)) {
   $base = [IO.Path]::GetFileNameWithoutExtension($adb)
   Write-Host "Checking $adb ..."
   $out = & alr --non-interactive exec -- `
      gprbuild -q -P should_fail/should_fail.gpr "-XSF_MAIN=$base" 2>&1 |
      Out-String
   if ($LASTEXITCODE -eq 0) {
      Write-Host "FAIL: $adb compiled successfully (should not)"
      $failed++
      continue
   }
   $flat = $out -replace '\r?\n', ''
   $missing = @($expected[$adb] | Where-Object {
      $flat -notmatch [regex]::Escape($_)
   })
   if ($missing.Count -ne 0) {
      foreach ($m in $missing) {
         Write-Host "FAIL: $adb missing expected text '$m'"
      }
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
