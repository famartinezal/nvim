param(
  [Parameter(Mandatory = $true, Position = 0)]
  [string]$SourceFile,
  [Parameter(Mandatory = $true, Position = 1)]
  [int]$Line
)

$ErrorActionPreference = 'Stop'
$nvimPath = Join-Path $env:ProgramFiles 'Neovim\bin\nvim.exe'
if (-not (Test-Path -LiteralPath $nvimPath)) {
  $nvimCommand = Get-Command nvim.exe -ErrorAction SilentlyContinue
  if (-not $nvimCommand) { $nvimCommand = Get-Command nvim -ErrorAction SilentlyContinue }
  if (-not $nvimCommand) { exit 1 }
  $nvimPath = $nvimCommand.Source
}

$serverFile = Join-Path $env:LOCALAPPDATA 'nvim-data\sumatra-nvim-server.txt'
if (Test-Path -LiteralPath $serverFile) {
  $server = (Get-Content -LiteralPath $serverFile -Raw).Trim()
  if ($server) {
    $sourceLiteral = $SourceFile.Replace("'", "''")
    $expression = "execute('edit ' . fnameescape('$sourceLiteral')) . execute('call cursor($Line, 1)')"
    & $nvimPath --server $server --remote-expr $expression
    if ($LASTEXITCODE -eq 0) { exit 0 }
  }
}

# Si Neovim no está abierto, abre el fuente en una instancia nueva.
Start-Process -FilePath $nvimPath -ArgumentList @("+$Line", "`"$SourceFile`"")
