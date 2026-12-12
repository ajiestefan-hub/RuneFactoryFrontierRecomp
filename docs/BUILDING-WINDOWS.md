# Building on Windows / Build di Windows

Status: the first build compiles and boots to Aurora graphics
initialisation on Linux (headless). The Windows build below follows the
same steps the Animal Parade recompilation documents; it has not been
run end-to-end on Windows yet. If a step fails, the error message says
where.

## 1. Install the tools

- **Git** — https://git-scm.com
- **.NET SDK 8** (8.0.200 or newer) — https://dotnet.microsoft.com/download
- **CMake** — https://cmake.org/download (tick "Add CMake to PATH")
- **Ninja** — `winget install Ninja-build.Ninja`
- **llvm-mingw** — https://github.com/mstorsjo/llvm-mingw/releases
  (the `ucrt-x86_64` build); unzip to e.g. `C:\llvm-mingw` and add
  `C:\llvm-mingw\bin` to PATH
- **Python 3** — https://www.python.org (`pip install capstone`)

Check each one in PowerShell: `git --version`, `dotnet --version`,
`cmake --version`, `ninja --version`, `x86_64-w64-mingw32-clang --version`.

## 2. Get the code and your disc

```powershell
git clone https://github.com/ajiestefan-hub/RuneFactoryFrontierRecomp
cd RuneFactoryFrontierRecomp
```

Extract your own disc (Rune Factory: Frontier USA, `RUFEMV`, revision 0)
with Dolphin: right-click the game → Properties → Filesystem →
right-click **Data Partition** → Extract Entire Partition, into
`orig\RUFEMV\` inside this repository, so that
`orig\RUFEMV\sys\main.dol` and `orig\RUFEMV\files\` exist.
`orig\` is git-ignored; your disc data never enters the repository.

```powershell
python tools\check_disc.py
```

## 3. WiiCompiled + patches

```powershell
cd ..
git clone https://github.com/patchzyy/wiicompiled
cd wiicompiled
git checkout 46a53da
git submodule update --init --recursive
$P = "..\RuneFactoryFrontierRecomp\patches\wiicompiled"
git apply $P\skip-calls-outside-ram.patch
git apply $P\foreign-game-addresses.patch
git apply $P\foreign-game-translator.patch
git -C aurora-main apply $P\aurora-storage-buffer.patch
git -C aurora-main apply $P\aurora-overrun-layout.patch
git -C aurora-main apply $P\aurora-interpolation-30fps.patch
git -C aurora-main apply $P\aurora-wide-picture.patch
git -C aurora-main apply $P\aurora-thread-load.patch
git -C aurora-main apply $P\aurora-readback-wait.patch
git -C aurora-main apply $P\aurora-fifo-batches.patch
git -C aurora-main apply $P\aurora-interpolation-shared-camera.patch
git -C aurora-main apply $P\aurora-unplaced-controllers.patch
```

## 4. Export the layer and translate

```powershell
cd ..\RuneFactoryFrontierRecomp
python tools\export_wiicompiled_map.py
python tools\export_wiicompiled_layer.py --wiicompiled ..\wiicompiled --out build\wiicompiled

cd ..\wiicompiled
mkdir projects\rune-factory-frontier\native -Force
copy ..\RuneFactoryFrontierRecomp\wiicompiled\RUFEMV.yml projects\rune-factory-frontier\recomp.yml
copy ..\RuneFactoryFrontierRecomp\wiicompiled\RUFEMV-MAP.txt projects\rune-factory-frontier\MAP.txt
copy ..\RuneFactoryFrontierRecomp\build\wiicompiled\native\natives.cpp projects\rune-factory-frontier\native\
copy ..\RuneFactoryFrontierRecomp\build\wiicompiled\guest_abi\*.inc runtime\include\guest_abi\

dotnet build translator\src\Translator.Cli\Translator.Cli.csproj -c Release
$env:RECOMP_RUFEMV_DOL = "$PWD\..\RuneFactoryFrontierRecomp\orig\RUFEMV\sys\main.dol"
$T = "dotnet translator\src\Translator.Cli\bin\Release\net8.0\Translator.Cli.dll"
$project = "projects/rune-factory-frontier/recomp.yml"
Invoke-Expression "$T translate-recursive 0x8000403C --project $project --outdir generated/functions --output-metadata generated/base_translation_metadata.json --production-source-bundle generated/base_translation_sources.bin --no-function-files"
Invoke-Expression "$T generate-data-init --project $project"
Invoke-Expression "$T emit-build-shards --project $project --base-metadata generated/base_translation_metadata.json --base-functions-dir generated/functions --native-source-dir projects/rune-factory-frontier/native --out generated/build_shards"
```

`generated\` is about 200 MB and contains game data; never upload it.

## 5. Compile the runtime

```powershell
cmake -S runtime -B native-build -G Ninja -DCMAKE_BUILD_TYPE=Release `
  -DCMAKE_C_COMPILER=x86_64-w64-mingw32-clang `
  -DCMAKE_CXX_COMPILER=x86_64-w64-mingw32-clang++ `
  -DCMAKE_RC_COMPILER=x86_64-w64-mingw32-windres `
  -DAURORA_DAWN_PROVIDER=package -DAURORA_SDL3_PROVIDER=vendor
cmake --build native-build --target WiiCompiled
```

The first configure downloads Dawn, SDL3 and more; the compile itself
takes a while (72 shards of translated code).

## 6. Run

In the runtime's `Config.toml`, set `[paths] dvd_root` to your extracted
disc folder (the one containing `files\` and `sys\`), then run
`native-build\WiiCompiled.exe`.

Known state: on Linux the game executes all 76 static constructors and
reaches Aurora window/GPU initialisation. What happens after that on a
real GPU — title screen, disc reads, audio — is Phase 4.
