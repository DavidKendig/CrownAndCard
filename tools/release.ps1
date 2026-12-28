# SPDX-License-Identifier: AGPL-3.0-or-later
<#
.SYNOPSIS
  Builds everything and publishes a GitHub release that installed launchers
  pick up as an update (GAME_DESIGN.md §13.12).

.DESCRIPTION
  1. Optionally bumps the build number (-Bump): 0.YY.BBB -> 0.YY.BBB+1.
  2. Builds the native game (with the HashLink runtime, fetched when it isn't
     in native\ yet), the web game, Haxen and the launcher, and packages the
     installer dist\CrownAndCard-Setup-<version>.exe plus the portable
     dist\CrownAndCard-<version>-win64.zip (+ .sha256).
  3. Creates GitHub release v<version> on DavidKendig/CrownAndCard with those
     attached (needs the GitHub CLI, `gh auth login`). The launcher's updater
     offers the Setup exe to installed copies.

  Commit and push the version bump before publishing, so the tag points at
  the code that built the release.

  It stops right away in a copy of the project without the manor's pictures,
  such as a clone from GitHub (tools\check_pictures.ps1).

  It also stops while the manor's secret rooms have glass walls
  (tools\check_secret_walls.ps1). -GlassWalls releases it anyway, for testing.

  -NotesFile takes the notes from a file instead (Markdown, any length). Use
  it for anything with quotes or line breaks: Windows PowerShell mangles
  those on a native command line.

  -Target is the branch or full commit id on GitHub to tag. Without it GitHub
  tags the default branch, which is wrong for a release built from another one.

.EXAMPLE
  powershell -File tools\release.ps1 -Bump -Notes "Controller support"
#>
param(
    [switch]$Bump,
    [string]$Notes = "",
    [string]$NotesFile = "",
    [string]$Target = "",
    [switch]$Draft,
    [switch]$GlassWalls
)
$ErrorActionPreference = "Stop"
$repo = Split-Path $PSScriptRoot -Parent
Push-Location $repo
try {
    & "$PSScriptRoot\check_pictures.ps1"
    if (-not $GlassWalls) { & "$PSScriptRoot\check_secret_walls.ps1" }
    if ($Bump) { python tools\version.py bump | Out-Host }
    $version = (Get-Content version.json -Raw | ConvertFrom-Json).version

    haxe build-hl.hxml
    if ($LASTEXITCODE -ne 0) { throw "Native game build failed (it needs the hlsdl and hlopenal libraries; see README.md)." }
    if (-not (Test-Path "native\hl.exe")) {
        & powershell -NoProfile -ExecutionPolicy Bypass -File tools\fetch_hashlink.ps1
        if ($LASTEXITCODE -ne 0) { throw "Fetching HashLink failed." }
    }
    haxe build-js.hxml
    if ($LASTEXITCODE -ne 0) { throw "Game build failed." }
    haxe haxen.hxml
    if ($LASTEXITCODE -ne 0) { throw "Haxen build failed." }
    $package = @("-Package") + $(if ($GlassWalls) { "-GlassWalls" })
    & powershell -NoProfile -ExecutionPolicy Bypass -File launcher\build.ps1 @package
    if ($LASTEXITCODE -ne 0) { throw "Launcher build failed." }

    $zip = "dist\CrownAndCard-$version-win64.zip"
    $setup = "dist\CrownAndCard-Setup-$version.exe"
    # The launcher's updater looks for the Setup exe; the zip is the portable build.
    $args = @("release", "create", "v$version", $setup, $zip, "$zip.sha256",
        "--repo", "DavidKendig/CrownAndCard",
        "--title", "Crown & Card $version")
    if ($NotesFile) { $args += @("--notes-file", $NotesFile) }
    else { $args += @("--notes", $(if ($Notes) { $Notes } else { "Crown & Card $version" })) }
    if ($Target) { $args += @("--target", $Target) }
    if ($Draft) { $args += "--draft" }
    gh @args
    if ($LASTEXITCODE -ne 0) { throw "gh release create failed." }
    Write-Host "Published v$version"
}
finally {
    Pop-Location
}
