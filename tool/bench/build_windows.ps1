[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$benchAppUserModelId = 'dev.satanshumishra.FieldNotesBench'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$architecture = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'x64' }
$built = Join-Path $root (Join-Path 'build\windows' (Join-Path $architecture 'runner\Profile'))
$bench = Join-Path $root 'build\bench\windows'

Push-Location -LiteralPath $root
$env:FIELD_NOTES_BENCH = '1'
try {
    & flutter build windows --profile --target lib/main_bench.dart
    if ($LASTEXITCODE -ne 0) {
        throw "The bench build failed with exit code $LASTEXITCODE."
    }
}
finally {
    Remove-Item -LiteralPath 'Env:FIELD_NOTES_BENCH' -ErrorAction SilentlyContinue
    Pop-Location
}

$executable = Join-Path $built 'field_notes.exe'
if (-not (Test-Path -LiteralPath $executable)) {
    throw "The bench build left no executable at $executable."
}
$identity = [System.Text.Encoding]::Unicode.GetBytes($benchAppUserModelId)
$image = [System.IO.File]::ReadAllBytes($executable)
$text = [System.BitConverter]::ToString($image).Replace('-', '')
$wanted = [System.BitConverter]::ToString($identity).Replace('-', '')
if (-not $text.Contains($wanted)) {
    throw "The bench executable does not carry the identity $benchAppUserModelId."
}

if (Test-Path -LiteralPath $bench) {
    Remove-Item -LiteralPath $bench -Recurse -Force
}
New-Item -ItemType Directory -Path $bench -Force | Out-Null
Copy-Item -Path (Join-Path $built '*') -Destination $bench -Recurse -Force
Write-Output (Join-Path $bench 'field_notes.exe')
