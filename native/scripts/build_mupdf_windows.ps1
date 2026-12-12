<#
.SYNOPSIS
  Builds MuPDF (pinned submodule third_party/mupdf) as static libraries for Windows x64, MSVC.

.DESCRIPTION
  Uses MuPDF's official Visual Studio solution (platform/win32/mupdf.sln) and builds only the library
  projects (libmupdf, libthirdparty, libresources and their dependencies) for Release and Debug.
  MuPDF sources are NOT modified: the platform toolset, output directories and "minimal fonts"
  defines are all passed from outside (MSBuild properties + the CL environment variable).

  Output: native/prebuilt/windows-x64/{Release,Debug}/*.lib   (git-ignored; this script is the source of truth)

.PARAMETER Configurations
  Which configurations to build. Default: Release, Debug.

.PARAMETER FullFonts
  Do not skip the optional font sets (see "Fonts" below). Default is the minimal set.

.NOTES
  Fonts: by default we define TOFU_CJK_EXT, TOFU_EMOJI and TOFU_HISTORIC, which stops MuPDF embedding the
  CJK extension, emoji and historic-script fonts (MuPDF's documented TOFU_* switches in
  include/mupdf/fitz/config.h). Basic CJK, Latin/Cyrillic/Greek, symbols and the Base-14 stay embedded.
#>
[CmdletBinding()]
param(
  [string[]]$Configurations = @('Release', 'Debug'),
  [switch]$FullFonts
)

$ErrorActionPreference = 'Stop'

$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$mupdf = Join-Path $repo 'third_party\mupdf'
$sln = Join-Path $mupdf 'platform\win32\mupdf.sln'
$outRoot = Join-Path $repo 'native\prebuilt\windows-x64'
$overrides = Join-Path $PSScriptRoot 'mupdf_win_overrides.targets'
$objRoot = Join-Path $repo 'native\prebuilt\obj\windows-x64'

if (-not (Test-Path $sln)) {
  throw "MuPDF solution not found at $sln. Run: git submodule update --init --recursive"
}
if (-not (Test-Path (Join-Path $mupdf 'thirdparty\zlib\zlib.h'))) {
  throw 'MuPDF thirdparty submodules are missing. Run: git submodule update --init --recursive'
}

# --- locate MSBuild (VS 2019+ with the C++ x64 toolset) ---------------------------------------
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
if (-not (Test-Path $vswhere)) { throw 'vswhere.exe not found: install Visual Studio Build Tools (C++ workload).' }
$msbuild = & $vswhere -latest -products * `
  -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 `
  -find 'MSBuild\**\Bin\MSBuild.exe' | Select-Object -First 1
if (-not $msbuild) {
  throw 'MSBuild with the C++ x64 toolset not found. Needed component: Microsoft.VisualStudio.Component.VC.Tools.x86.x64 (and a Windows 10/11 SDK).'
}
Write-Host "MSBuild: $msbuild"

# --- minimal fonts, passed through the compiler's CL environment variable ----------------------
$oldCl = $env:CL
if (-not $FullFonts) {
  $env:CL = (($oldCl, '/DTOFU_CJK_EXT', '/DTOFU_EMOJI', '/DTOFU_HISTORIC') | Where-Object { $_ }) -join ' '
}

# Library projects only (no viewer/tools). MSBuild builds their ProjectReferences first.
$targets = 'libmupdf;libthirdparty;libresources'

try {
  foreach ($cfg in $Configurations) {
    $out = Join-Path $outRoot $cfg
    $obj = Join-Path $objRoot $cfg
    New-Item -ItemType Directory -Force -Path $out, $obj | Out-Null
    Write-Host "=== MuPDF $cfg x64 -> $out"
    # Trailing backslash is required on OutDir/MupdfObjRoot. v143 = VS 2022 toolset (project files say v142).
    & $msbuild $sln "/t:$targets" `
      "/p:Configuration=$cfg" '/p:Platform=x64' '/p:PlatformToolset=v143' `
      "/p:OutDir=$out\" "/p:MupdfBinDir=$out\" "/p:MupdfObjRoot=$obj\" "/p:ForceImportBeforeCppTargets=$overrides" `
      '/m' '/nologo' '/v:minimal' '/nr:false'
    if ($LASTEXITCODE -ne 0) { throw "MSBuild failed for $cfg (exit $LASTEXITCODE)" }
  }
}
finally {
  $env:CL = $oldCl
}

foreach ($cfg in $Configurations) {
  $dir = Join-Path $outRoot $cfg
  Write-Host "--- $dir"
  Get-ChildItem $dir -Filter *.lib | ForEach-Object {
    '{0,-28} {1,10:N1} MB' -f $_.Name, ($_.Length / 1MB)
  }
}
