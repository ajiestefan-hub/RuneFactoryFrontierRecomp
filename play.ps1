# Rune Factory: Frontier recomp - one-click build and play (Windows).
# Every step is skipped when already done. Your disc data stays in
# orig\RUFEMV and is never uploaded anywhere.

$ErrorActionPreference = "Stop"
$Repo = $PSScriptRoot
$Wii = Join-Path $Repo "build\wiicompiled-src"
$Disc = Join-Path $Repo "orig\RUFEMV"
$Exe = Join-Path $Wii "native-build\WiiCompiled.exe"

function Step($msg) { Write-Host "`n=== $msg" -ForegroundColor Cyan }
function Check($what) {
    if ($LASTEXITCODE -ne 0) {
        Write-Host "`nStep failed: $what (exit $LASTEXITCODE). Scroll up for the first error and send it." -ForegroundColor Red
        exit 1
    }
}
function Need($cmd, $hint) {
    if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) {
        Write-Host "Missing tool: $cmd`n$hint" -ForegroundColor Red
        exit 1
    }
}

Step "Checking tools"
Need git "Install from https://git-scm.com"
Need dotnet "Install .NET SDK 8 from https://dotnet.microsoft.com/download"
Need cmake "Install from https://cmake.org/download (tick Add to PATH)"
Need ninja "Run: winget install Ninja-build.Ninja"
Need x86_64-w64-mingw32-clang "Unzip llvm-mingw (ucrt-x86_64) and add its bin folder to PATH: https://github.com/mstorsjo/llvm-mingw/releases"
Need python "Install Python 3 from https://www.python.org"
$capstoneOk = $true
try { python -c "import capstone" 2>$null; if ($LASTEXITCODE -ne 0) { $capstoneOk = $false } }
catch { $capstoneOk = $false }
if (-not $capstoneOk) {
    Step "Installing the capstone Python package (first run only)"
    python -m pip install capstone
}

Step "Checking your disc"
if (-not (Test-Path (Join-Path $Disc "sys\main.dol"))) {
    Write-Host @"
Disc not found. Extract your own Rune Factory: Frontier (USA) disc first:
  Dolphin -> right-click the game -> Properties -> Filesystem ->
  right-click Data Partition -> Extract Entire Partition
into this folder:
  $Disc
so that orig\RUFEMV\sys\main.dol and orig\RUFEMV\files\ exist,
then run play.cmd again.
"@ -ForegroundColor Yellow
    exit 1
}
python (Join-Path $Repo "tools\check_disc.py")
if ($LASTEXITCODE -ne 0) { Write-Host "Disc check failed; see above." -ForegroundColor Red; exit 1 }

if (-not (Test-Path (Join-Path $Wii ".git"))) {
    Step "Downloading WiiCompiled (first run only)"
    New-Item -ItemType Directory -Force (Join-Path $Repo "build") | Out-Null
    git clone https://github.com/patchzyy/wiicompiled $Wii
    git -C $Wii checkout 46a53da
    git -C $Wii submodule update --init --recursive
}

# Apply the WiiCompiled/Aurora patches, verifying each one. A silently
# failed patch leaves the translator in PAL mode (guest region 0).
$PatchDir = Join-Path $Repo "patches\wiicompiled"
$patchChanged = $false
$runtimePatchChanged = $false
function ApplyPatch($dir, $name, $fullRebuild = $false) {
    $patchFile = Join-Path $PatchDir "$name.patch"
    $applied = $true
    try { git -C $dir apply --check --reverse $patchFile 2>$null; if ($LASTEXITCODE -ne 0) { $applied = $false } }
    catch { $applied = $false }
    if (-not $applied) {
        # A later patch may have edited the same lines, so neither reverse
        # nor forward applies. If the patch's added lines are already in
        # the target files, it is applied.
        $added = @()
        $target = $null
        foreach ($line in Get-Content $patchFile) {
            if ($line -match '^\+\+\+ b/(.+)$') { $target = Join-Path $dir $Matches[1] }
            elseif ($line -match '^\+(?!\+\+)(.+)$' -and $target) {
                $added += [pscustomobject]@{ File = $target; Text = $Matches[1].Trim() }
            }
        }
        $found = 0
        foreach ($a in $added) {
            if ($a.Text -and (Test-Path $a.File) -and (Select-String -Path $a.File -SimpleMatch $a.Text -Quiet)) { $found++ }
        }
        $present = $added.Count -gt 0 -and ($found -eq $added.Count -or ($name -notin @("rff-kpad-keyboard","rff-axdrain6","rff-drain-pump","rff-drain-done","rff-drain-node","rff-drain-orphan","rff-no-autopress","rff-classic-stick","rff-hangwatch-scst","rff-hangwatch-busy","rff-hangwatch-busy2","rff-hangwatch-busy3","rff-hangwatch-entry","rff-drain-done","rff-drain-node","rff-drain-orphan","rff-no-autopress","rff-classic-stick","rff-hangwatch-scst","rff-hangwatch-busy","rff-hangwatch-busy2","rff-hangwatch-busy3","rff-hangwatch-entry","rff-drain-orphan","rff-no-autopress","rff-classic-stick","rff-hangwatch-scst","rff-hangwatch-busy","rff-hangwatch-busy2","rff-hangwatch-busy3","rff-hangwatch-entry","rff-classic-stick","rff-hangwatch-scst","rff-hangwatch-busy","rff-hangwatch-busy2","rff-hangwatch-busy3","rff-hangwatch-entry","rff-hangwatch-busy","rff-hangwatch-busy2","rff-hangwatch-busy3","rff-hangwatch-entry","rff-hangwatch-busy3","rff-hangwatch-entry") -and $found -gt ($added.Count / 2)))
        if ($present) { return }
        git -C $dir apply $patchFile
        Check "applying patch $name"
        if ($fullRebuild) { $script:patchChanged = $true } else { $script:runtimePatchChanged = $true }
    }
}
foreach ($p in "skip-calls-outside-ram","foreign-game-addresses","foreign-game-translator") {
    ApplyPatch $Wii $p $true
}
foreach ($p in "rff-vi-mmio","rff-vi-mmio-checked","rff-vi-mmio-zero","rff-mmio-all","rff-gx-stubs-noop","rff-exilock","rff-bta-deviceup","rff-hangwatch-vi","rff-hangwatch-threads","rff-hangwatch-ctx","rff-gxdrawdone","rff-viwait-poll","rff-hangwatch-state","rff-dvd-log","rff-hangwatch-loadq","rff-dvd-status","rff-hangwatch-gate","rff-hangwatch-fade","rff-hangwatch-pad","rff-kpadread","rff-kpad-log","rff-kpad-call-log","rff-kpad-pad-log","rff-kpad-keyboard","rff-kpad-autopress","rff-wpadprobe","rff-hangwatch-sched","rff-dvd-sync-log","rff-hangwatch-cur","rff-inline-snd-loader","rff-tplbind","rff-arena-seed","rff-arena-log","rff-hangwatch-scene2","rff-worker-inline","rff-classic","rff-axdrain6","rff-drain-pump","rff-drain-done","rff-drain-node","rff-drain-orphan","rff-no-autopress","rff-classic-stick","rff-hangwatch-scst","rff-hangwatch-busy","rff-hangwatch-busy2","rff-hangwatch-busy3","rff-hangwatch-entry","rff-drain-done","rff-drain-node","rff-drain-orphan","rff-no-autopress","rff-classic-stick","rff-hangwatch-scst","rff-hangwatch-busy","rff-hangwatch-busy2","rff-hangwatch-busy3","rff-hangwatch-entry") {
    ApplyPatch $Wii $p
}
foreach ($p in "aurora-storage-buffer","aurora-overrun-layout","aurora-interpolation-30fps",
               "aurora-wide-picture","aurora-thread-load","aurora-readback-wait",
               "aurora-fifo-batches","aurora-interpolation-shared-camera",
               "aurora-unplaced-controllers") {
    ApplyPatch (Join-Path $Wii "aurora-main") $p
}
if ($patchChanged) {
    Step "Patches applied; clearing translator and build outputs"
    Remove-Item -Recurse -Force (Join-Path $Wii "translator\src\Translator.Cli\bin") -ErrorAction SilentlyContinue
    Remove-Item -Recurse -Force (Join-Path $Wii "generated") -ErrorAction SilentlyContinue
    Remove-Item -Recurse -Force (Join-Path $Wii "native-build") -ErrorAction SilentlyContinue
    Remove-Item -Force (Join-Path $Repo "build\.layer-stamp") -ErrorAction SilentlyContinue
}
if ($runtimePatchChanged -and -not $patchChanged) {
    # Runtime-only patch: ninja recompiles just the touched files.
    Step "Runtime patch applied; incremental rebuild"
    Remove-Item -Force (Join-Path $Wii "native-build\WiiCompiled.exe") -ErrorAction SilentlyContinue
}

# llvm-mingw has no C++/WinRT headers; music_attenuation.cpp (external-media
# detection, Mario Kart addresses) must compile without them.
$music = Join-Path $Wii "runtime\src\music_attenuation.cpp"
$musicText = Get-Content $music -Raw
if ($musicText -notmatch "RFF_HAVE_WINRT") {
    $musicText = $musicText.Replace("#if defined(_WIN32)", "#if defined(_WIN32) && defined(RFF_HAVE_WINRT)")
    $musicText = "#if defined(_WIN32) && __has_include(<winrt/base.h>)`n#define RFF_HAVE_WINRT 1`n#endif`n" + $musicText
    Set-Content $music $musicText
}

Step "Exporting the native layer"
python (Join-Path $Repo "tools\export_wiicompiled_map.py")
python (Join-Path $Repo "tools\export_wiicompiled_layer.py") --wiicompiled $Wii --out (Join-Path $Repo "build\wiicompiled")
$Proj = Join-Path $Wii "projects\rune-factory-frontier"
New-Item -ItemType Directory -Force (Join-Path $Proj "native") | Out-Null
Copy-Item (Join-Path $Repo "wiicompiled\RUFEMV.yml") (Join-Path $Proj "recomp.yml") -Force
Copy-Item (Join-Path $Repo "wiicompiled\RUFEMV-MAP.txt") (Join-Path $Proj "MAP.txt") -Force
Copy-Item (Join-Path $Repo "build\wiicompiled\native\natives.cpp") (Join-Path $Proj "native\") -Force
Copy-Item (Join-Path $Repo "build\wiicompiled\guest_abi\*.inc") (Join-Path $Wii "runtime\include\guest_abi\") -Force

$Translator = Join-Path $Wii "translator\src\Translator.Cli\bin\Release\net8.0\Translator.Cli.dll"
if (-not (Test-Path $Translator)) {
    Step "Building the translator (first run only)"
    dotnet build (Join-Path $Wii "translator\src\Translator.Cli\Translator.Cli.csproj") -c Release
    Check "building the translator"
}

# Re-translate when the native layer changed (new SDK names etc.), or the
# generated dispatch table goes stale against natives.cpp.
$stampFile = Join-Path $Repo "build\.layer-stamp"
$layerHash = "v4" + (Get-FileHash (Join-Path $Proj "native\natives.cpp")).Hash + (Get-FileHash (Join-Path $Proj "MAP.txt")).Hash + (Get-FileHash (Join-Path $Repo "build\wiicompiled\guest_abi\foreign_game_addresses.inc")).Hash
if ((-not (Test-Path $stampFile)) -or ((Get-Content $stampFile -Raw).Trim() -ne $layerHash)) {
    Step "Native layer changed; re-translating"
    Remove-Item -Recurse -Force (Join-Path $Wii "generated") -ErrorAction SilentlyContinue
    # Header dependencies on guest_abi/*.inc are not tracked reliably;
    # a stale object keeps the old address table. Rebuild clean.
    Remove-Item -Recurse -Force (Join-Path $Wii "native-build") -ErrorAction SilentlyContinue
}
if (-not (Test-Path (Join-Path $Wii "generated\build_shards\shards.cmake"))) {
    Step "Translating the game code (first run only, about a minute)"
    $env:RECOMP_RUFEMV_DOL = Join-Path $Disc "sys\main.dol"
    Push-Location $Wii
    try {
        dotnet $Translator translate-recursive 0x8000403C --project projects/rune-factory-frontier/recomp.yml --outdir generated/functions --output-metadata generated/base_translation_metadata.json --production-source-bundle generated/base_translation_sources.bin --no-function-files
        dotnet $Translator generate-data-init --project projects/rune-factory-frontier/recomp.yml
        dotnet $Translator emit-build-shards --project projects/rune-factory-frontier/recomp.yml --base-metadata generated/base_translation_metadata.json --base-functions-dir generated/functions --native-source-dir projects/rune-factory-frontier/native --out generated/build_shards
        Check "translating the game code"
    } finally { Pop-Location }
    Set-Content $stampFile $layerHash
}

if (-not (Test-Path $Exe)) {
    Step "Compiling the game (first run only, this takes a while)"
    cmake -S (Join-Path $Wii "runtime") -B (Join-Path $Wii "native-build") -G Ninja `
        -DCMAKE_BUILD_TYPE=Release `
        -DCMAKE_C_COMPILER=x86_64-w64-mingw32-clang `
        -DCMAKE_CXX_COMPILER=x86_64-w64-mingw32-clang++ `
        -DCMAKE_RC_COMPILER=x86_64-w64-mingw32-windres `
        -DAURORA_DAWN_PROVIDER=package -DAURORA_SDL3_PROVIDER=vendor
    Check "configuring the build"
    cmake --build (Join-Path $Wii "native-build") --target WiiCompiled
    Check "compiling the game"
}

Step "Starting Rune Factory: Frontier"
$ConfigDir = Join-Path $Wii "native-build"
# The runtime reads Config.toml from %LOCALAPPDATA%\WiiCompiled, not the exe folder.
$AppConfigDir = Join-Path $env:LOCALAPPDATA "WiiCompiled"
New-Item -ItemType Directory -Force $AppConfigDir | Out-Null
$Config = Join-Path $AppConfigDir "Config.toml"
$dvdRoot = $Disc -replace '\\','/'
if (Test-Path $Config) {
    $text = Get-Content $Config -Raw
    if ($text -match '(?m)^#?\s*dvd_root\s*=') {
        $text = $text -replace '(?m)^#?\s*dvd_root\s*=.*', "dvd_root = '$dvdRoot'"
    } else {
        $text += "`n[paths]`ndvd_root = '$dvdRoot'`n"
    }
    Set-Content $Config $text
} else {
    Set-Content $Config "[paths]`ndvd_root = '$dvdRoot'`n"
}
Push-Location $ConfigDir
try { & $Exe } finally { Pop-Location }
