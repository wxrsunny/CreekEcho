param(
  [Parameter(Mandatory = $true)][string]$DevEcoHome,
  [switch]$UseUncompressedResources
)

$ErrorActionPreference = 'Stop'
$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$ide = (Resolve-Path -LiteralPath $DevEcoHome).Path
$node = Join-Path $ide 'tools\node\node.exe'
$hvigor = Join-Path $ide 'tools\hvigor\hvigor'
$plugin = Join-Path $ide 'tools\hvigor\hvigor-ohos-plugin\index.js'
foreach ($item in @($node, "$hvigor\bin\hvigor.js", $plugin)) {
  if (!(Test-Path -LiteralPath $item -PathType Leaf)) { throw "Missing DevEco 5.0.5 component: $item" }
}

$cache = Join-Path $project '.hvigor\local-build'
$modules = Join-Path $cache 'node_modules'
$alias = Join-Path $modules '@ohos\hvigor'
$pluginAlias = Join-Path $modules '@ohos\hvigor-ohos-plugin'
[void][IO.Directory]::CreateDirectory($pluginAlias)
if (!(Test-Path -LiteralPath $alias)) {
  New-Item -ItemType Junction -Path $alias -Target $hvigor | Out-Null
} elseif ((Get-Item -LiteralPath $alias).Target -ne $hvigor) {
  throw "Existing build cache points to a different DevEco installation: $alias"
}
[IO.File]::WriteAllText((Join-Path $pluginAlias 'package.json'), (@{main=$plugin} | ConvertTo-Json -Compress))

$variables = @('DEVECO_SDK_HOME','JAVA_HOME','HVIGOR_USER_HOME','NODE_PATH','NODE_OPTIONS')
$previous = @{}
foreach ($name in $variables) { $previous[$name] = [Environment]::GetEnvironmentVariable($name,'Process') }

Push-Location -LiteralPath $project
try {
  $env:DEVECO_SDK_HOME = Join-Path $ide 'sdk'
  $env:JAVA_HOME = Join-Path $ide 'jbr'
  $env:HVIGOR_USER_HOME = Join-Path $cache 'user'
  $env:NODE_PATH = $modules
  $env:NODE_OPTIONS = '--preserve-symlinks --preserve-symlinks-main'
  $cli = @()
  if ($UseUncompressedResources) {
    $cli += @('--require', (Join-Path $PSScriptRoot 'uncompressed-resources.cjs'))
  }
  & $node @cli "$alias\bin\hvigor.js" --mode module -p product=default -p module=entry@default assembleHap --no-daemon
  if ($LASTEXITCODE -ne 0) { throw "Hvigor exited with code $LASTEXITCODE" }
  Write-Output (Join-Path $project 'entry\build\default\outputs\default\entry-default-unsigned.hap')
} finally {
  Pop-Location
  foreach ($name in $variables) { [Environment]::SetEnvironmentVariable($name,$previous[$name],'Process') }
}
