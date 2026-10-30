[CmdletBinding()]
param([switch]$Execute)
$ErrorActionPreference = 'Stop'
$retireRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).ProviderPath
$retireRelativePaths = @(
    'cognitive_quizzes_7_domains\sources\analogy_questions',
    'cognitive_quizzes_7_domains\sources\OpenTriviaQA',
    'cognitive_quizzes_7_domains\reports',
    'cognitive_quizzes_7_domains\tools',
    'cognitive_quizzes_7_domains\stimuli',
    'assets\datasets',
    'tools\build_question_bank.py'
)
$retireTargets = @()
foreach ($retireRelativePath in $retireRelativePaths) {
    $retireAbsolute = [IO.Path]::GetFullPath((Join-Path $retireRoot $retireRelativePath))
    if (-not $retireAbsolute.StartsWith($retireRoot + '\', [StringComparison]::OrdinalIgnoreCase)) { throw 'Target escaped workspace.' }
    if (-not (Test-Path -LiteralPath $retireAbsolute)) { continue }
    $retireItem = Get-Item -LiteralPath $retireAbsolute -Force
    if ($retireItem.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Refusing a reparse point.' }
    $retireFiles = if ($retireItem.PSIsContainer) { @(Get-ChildItem -LiteralPath $retireAbsolute -Force -File -Recurse) } else { @($retireItem) }
    if ($retireItem.PSIsContainer -and @(Get-ChildItem -LiteralPath $retireAbsolute -Force -Recurse | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint }).Count -gt 0) { throw 'Refusing nested reparse points.' }
    $retireTargets += [PSCustomObject]@{ Path=$retireAbsolute; Relative=$retireRelativePath; Directory=$retireItem.PSIsContainer; Files=$retireFiles.Count; Bytes=($retireFiles | Measure-Object -Property Length -Sum).Sum }
}
$retireTargets | Select-Object Relative,Files,Bytes | Format-Table -AutoSize
if (-not $Execute) { Write-Output 'Preview only. Use -Execute after replacement validation.'; return }
if ($retireTargets.Count -eq 0) { Write-Output 'Already retired; keeping the existing retirement report.'; return }
if (-not (Test-Path -LiteralPath (Join-Path $retireRoot 'cognitive_health_data\bundled\manifest.json'))) { throw 'Replacement pack is missing.' }
$retirePack = Get-Content -LiteralPath (Join-Path $retireRoot 'cognitive_health_data\bundled\manifest.json') -Encoding UTF8 -Raw | ConvertFrom-Json
if ($retirePack.entry_count -ne 300) { throw 'Replacement pack has not met its content count.' }
$retireCatalogHash = (Get-FileHash -LiteralPath (Join-Path $retireRoot 'cognitive_health_data\bundled\catalog.json') -Algorithm SHA256).Hash.ToLowerInvariant()
if ($retireCatalogHash -ne $retirePack.catalog_sha256) { throw 'Replacement catalog checksum mismatch.' }
# All absolute paths have been verified before any recursive deletion.
foreach ($retireTarget in $retireTargets) {
    if ($retireTarget.Directory) { Remove-Item -LiteralPath $retireTarget.Path -Recurse -Force }
    else { Remove-Item -LiteralPath $retireTarget.Path -Force }
}
$retireReport = [ordered]@{
    date='2026-10-30'; status='executed'; replacement='cognitive_health_data/bundled/manifest.json';
    reason='Discarded unused full English banks, obsolete generated shards and metadata/tools; retained nonverbal references, notices and existing Korean demo.';
    removed=@($retireTargets | Select-Object Relative,Files,Bytes);
    retained=@('cognitive_health_data/references/sources/pebl','cognitive_health_data/references/sources/jspsych-timelines','cognitive_health_data/references/demo','cognitive_health_data/bundled')
}
$retireReport | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $retireRoot 'cognitive_health_data\curation\legacy_retirement.json') -Encoding UTF8
Write-Output 'Retirement complete; report saved to cognitive_health_data/curation/legacy_retirement.json'
