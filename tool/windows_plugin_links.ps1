# Creates the Windows plugin folders Flutter normally builds as symlinks.
#
# Why: Flutter needs symlinks under windows/flutter/ephemeral/.plugin_symlinks.
# Windows only allows users to create symlinks when Developer Mode is on or the
# shell is elevated. Junctions, however, are allowed for normal users, and
# Dart/Flutter treats them as links. This script mirrors the entries in
# .flutter-plugins-dependencies with junctions instead.
#
# Run it after `flutter pub get` adds or updates a Windows plugin:
#   powershell -ExecutionPolicy Bypass -File tool\windows_plugin_links.ps1

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$depsFile = Join-Path $root '.flutter-plugins-dependencies'
if (-not (Test-Path -LiteralPath $depsFile)) {
  throw 'Run "flutter pub get" once before creating plugin links.'
}

$deps = Get-Content -LiteralPath $depsFile -Raw | ConvertFrom-Json
$plugins = @($deps.plugins.windows)
$linkDir = Join-Path $root 'windows\flutter\ephemeral\.plugin_symlinks'
New-Item -ItemType Directory -Force -Path $linkDir | Out-Null

foreach ($plugin in $plugins) {
  $name = $plugin.name
  $target = ($plugin.path -replace '\\\\', '\')
  $dest = Join-Path $linkDir $name

  if (-not (Test-Path -LiteralPath $target)) {
    throw "Plugin folder is missing for $name`: $target"
  }

  if (Test-Path -LiteralPath $dest) {
    # rmdir removes a junction itself and never touches the target folder.
    cmd /c rmdir "$dest" | Out-Null
    if (Test-Path -LiteralPath $dest) {
      throw "Could not replace $dest. Close apps using it and try again."
    }
  }

  cmd /c mklink /J "$dest" "$target" | Out-Null
  if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $dest)) {
    throw "Could not link $name to $target"
  }

  Write-Host "linked $name"
}

Write-Host "Windows plugin links are ready."
