# SPDX-License-Identifier: AGPL-3.0-or-later
<#
.SYNOPSIS
  Stops with a message while the manor's secret rooms still have glass walls.

.DESCRIPTION
  The glass is there to try the rooms out (GAME_DESIGN.md §4.5). Players
  mustn't see them. tools\release.ps1 and launcher\build.ps1 -Package run this
  first; their -GlassWalls switch leaves it out, for a package made for testing.
#>
$ErrorActionPreference = "Stop"
$map = Join-Path (Split-Path $PSScriptRoot -Parent) "res\maps\manor.json"
if ((Get-Content $map -Raw) -match '"secretWalls"\s*:\s*"clear"') {
    throw "The secret rooms still have glass walls, so players would see them. Set SECRET_WALLS = `"solid`" in tools\manor\build_manor.py, run it, and build the games again. For a package with the glass, meant for testing, use -GlassWalls."
}
