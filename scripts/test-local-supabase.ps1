$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
Set-Location $repo

Write-Output '== Supabase CLI =='
& cmd /c npx --yes supabase --version

Write-Output '== Starting local Supabase runtime =='
& cmd /c npx --yes supabase start
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Output '== Resetting local database and applying migrations/seed =='
& cmd /c npx --yes supabase db reset
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Output '== Running pgTAP tests =='
& cmd /c npx --yes supabase test db
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
