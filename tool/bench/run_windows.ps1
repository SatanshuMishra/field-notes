[CmdletBinding()]
param(
    [ValidatePattern('^[a-z]+(,[a-z]+)*$')]
    [string]$Plan,
    [ValidatePattern('^[1-9][0-9]{0,5}x[1-9][0-9]{0,5}$')]
    [string]$Size,
    [ValidateRange(1, 86400)]
    [int]$Seconds,
    [switch]$Float
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$executable = Join-Path $root 'build\bench\windows\field_notes.exe'
$results = Join-Path ([System.IO.Path]::GetTempPath()) 'fn_bench'

if (-not (Test-Path -LiteralPath $executable)) {
    throw "No bench app at $executable; build it with tool/bench/build_windows.ps1."
}

$values = @{
    BENCH_PLAN    = $Plan
    BENCH_SIZE    = $Size
    BENCH_SECONDS = if ($PSBoundParameters.ContainsKey('Seconds')) { [string]$Seconds } else { '' }
    BENCH_WINDOW  = if ($Float) { 'float' } else { 'normal' }
}
$previous = @{}
foreach ($name in $values.Keys) {
    $previous[$name] = [System.Environment]::GetEnvironmentVariable($name, 'Process')
    $value = $values[$name]
    if ([string]::IsNullOrEmpty($value)) {
        [System.Environment]::SetEnvironmentVariable($name, $null, 'Process')
    }
    else {
        [System.Environment]::SetEnvironmentVariable($name, $value, 'Process')
    }
}

$started = Get-Date
try {
    $process = Start-Process -FilePath $executable -WorkingDirectory (Split-Path -Parent $executable) -Wait -PassThru
}
finally {
    foreach ($name in $previous.Keys) {
        [System.Environment]::SetEnvironmentVariable($name, $previous[$name], 'Process')
    }
}

if (Test-Path -LiteralPath $results) {
    Get-ChildItem -LiteralPath $results -Filter '*.json' -File |
        Where-Object { $_.LastWriteTime -ge $started } |
        Sort-Object -Property LastWriteTime |
        ForEach-Object { Write-Output $_.FullName }
}
exit $process.ExitCode
