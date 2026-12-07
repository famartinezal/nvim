param(
  [Parameter(Mandatory = $true, Position = 0)]
  [string]$RBinary
)

$clear = $env:NV_CONSOLA_CLEAR_ENV
Remove-Item Env:NV_CONSOLA_CLEAR_ENV -ErrorAction SilentlyContinue
if ($clear) {
  foreach ($name in $clear.Split(',')) {
    if ($name) {
      Remove-Item -LiteralPath "Env:$name" -ErrorAction SilentlyContinue
    }
  }
}

# Clear the startup command before launching Radian.
Clear-Host

$python = $env:NV_CONSOLA_PYTHON
Remove-Item Env:NV_CONSOLA_PYTHON -ErrorAction SilentlyContinue
if (-not (Test-Path -LiteralPath $python)) {
  Write-Error "No se encontró Python de Radian: $python"
  exit 1
}

& $python -m radian --r-binary $RBinary --quiet --profile (Join-Path $PSScriptRoot 'radian_perfil.R')
if ($?) { exit }
