#Requires -Version 7.0
<#
.SYNOPSIS
  Migrate local VS Code user data and extensions into a portable data folder.

.DESCRIPTION
  Copies the full user-data directory (%APPDATA%\Code) and the extensions
  directory (%USERPROFILE%\.vscode\extensions) into <TargetRoot>\data\,
  and copies the runtime arguments file (%USERPROFILE%\.vscode\argv.json)
  into <TargetRoot>\data\argv.json, using the layout VS Code expects in
  Portable Mode:
      data\user-data\   <- from %APPDATA%\Code
      data\extensions\  <- from %USERPROFILE%\.vscode\extensions
      data\argv.json    <- from %USERPROFILE%\.vscode\argv.json

  argv.json is NOT inside either source directory. VS Code generates a
  fresh default one on first portable launch, losing settings such as
  locale. Copying it explicitly preserves those runtime options.

  Portable Mode is triggered by the presence of the data folder next to
  Code.exe. This script does NOT enable portable mode by itself and does
  NOT download or modify VS Code. It only copies data.

  History (local file edit history) is excluded from the copy.

  Existing target data is NOT deleted. The script copies on top; if a
  target file is newer it is skipped unless -Force is given.

.PARAMETER TargetRoot
  Folder that contains (or will contain) Code.exe, i.e. the root of the
  portable VS Code install, typically on removable storage.

.PARAMETER Force
  Overwrite newer files in the target instead of skipping them.

.EXAMPLE
  .\migrate-vscode-data.ps1 -TargetRoot 'X:\VSCode'
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$TargetRoot,

    [switch]$Force
)

$ErrorActionPreference = 'Stop'

$sourceUserData = Join-Path $env:APPDATA 'Code'
$sourceExtensions = Join-Path $env:USERPROFILE '.vscode\extensions'
$sourceArgv = Join-Path $env:USERPROFILE '.vscode\argv.json'
$targetData = Join-Path $TargetRoot 'data'
$targetUserData = Join-Path $targetData 'user-data'
$targetExtensions = Join-Path $targetData 'extensions'
$targetArgv = Join-Path $targetData 'argv.json'

function Test-SourcePath {
    param([string]$Path, [string]$Label)
    if (-not (Test-Path -LiteralPath $Path)) {
        throw "$Label not found: $Path"
    }
}

function Invoke-Robocopy {
    param(
        [string]$Source,
        [string]$Destination,
        [string[]]$ExtraArgs = @()
    )

    $rcArgs = @(
        $Source, $Destination,
        '/E',
        '/R:2', '/W:2',
        '/NFL', '/NDL', '/NP',
        '/XD', 'History'
    )
    if ($Force) {
        $rcArgs += @('/IS', '/IT')
    }
    $rcArgs += $ExtraArgs

    Write-Host "  robocopy `"$Source`" -> `"$Destination`""
    & robocopy.exe @rcArgs | Out-Null
    $code = $LASTEXITCODE
    if ($code -ge 8) {
        throw "robocopy failed with exit code $code for $Source -> $Destination"
    }
    return $code
}

Write-Host 'VS Code portable data migration'
Write-Host ''

Test-SourcePath -Path $sourceUserData -Label 'User data directory'
Test-SourcePath -Path $sourceExtensions -Label 'Extensions directory'

if (-not (Test-Path -LiteralPath $TargetRoot)) {
    throw "TargetRoot does not exist: $TargetRoot  (unzip the VS Code ZIP there first)"
}

if (-not (Test-Path -LiteralPath $targetData)) {
    $null = New-Item -ItemType Directory -Path $targetData
}
if (-not (Test-Path -LiteralPath $targetUserData)) {
    $null = New-Item -ItemType Directory -Path $targetUserData
}
if (-not (Test-Path -LiteralPath $targetExtensions)) {
    $null = New-Item -ItemType Directory -Path $targetExtensions
}

$running = @(Get-Process -Name Code -ErrorAction SilentlyContinue)
Write-Host 'Preflight:'
Write-Host "  VS Code processes running: $($running.Count)"
if ($running.Count -gt 0) {
    Write-Warning 'VS Code is running. Quit all Code windows before copying, or state.vscdb may be copied mid-write.'
}
Write-Host ''

Write-Host 'Copying user data (excluding History)...'
Invoke-Robocopy -Source $sourceUserData -Destination $targetUserData | Out-Null
Write-Host ''

Write-Host 'Copying extensions...'
Invoke-Robocopy -Source $sourceExtensions -Destination $targetExtensions | Out-Null
Write-Host ''

Write-Host 'Copying runtime arguments (argv.json)...'
if (Test-Path -LiteralPath $sourceArgv) {
    Copy-Item -LiteralPath $sourceArgv -Destination $targetArgv -Force
    Write-Host "  $sourceArgv -> $targetArgv"
} else {
    Write-Warning "Source argv.json not found, skipped: $sourceArgv"
}
Write-Host ''

Write-Host 'Result layout:'
Write-Host "  $targetUserData"
Write-Host "  $targetExtensions"
Write-Host "  $targetArgv"
Write-Host ''
Write-Host 'Done. Keep %APPDATA%\Code and ~/.vscode\extensions as backup until verified.'
