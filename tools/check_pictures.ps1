# SPDX-License-Identifier: AGPL-3.0-or-later
<#
.SYNOPSIS
  Stops with a message when this copy of the project doesn't have the manor's pictures.

.DESCRIPTION
  The game builds without res\manor\*.png, but the build then stops at its first
  screen. The pictures aren't on GitHub, so a copy cloned from there can't make
  a release. tools\release.ps1 and the Release (Windows) workflow run this first.
#>
$ErrorActionPreference = "Stop"
$manor = Join-Path (Split-Path $PSScriptRoot -Parent) "res\manor"
if (-not (Test-Path (Join-Path $manor "*.png"))) {
    throw "The manor's pictures (res\manor\*.png) aren't in this copy of the project, so the game built from it wouldn't start. They aren't on GitHub. Make the release on a PC that has them, with tools\release.ps1."
}
