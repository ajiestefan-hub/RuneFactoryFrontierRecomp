# Rune Factory: Frontier – native PC port (work in progress)

A native PC port of *Rune Factory: Frontier* (Wii) by static recompilation:
the game's PowerPC code is translated to C++ and compiled for your computer,
and the Wii it expects is provided by
[WiiCompiled](https://github.com/patchzyy/wiicompiled)'s runtime. There is no
emulator. It follows the same path as the *Harvest Moon: Animal Parade*
recompilation ([HarvestMoonAnimalParadeRecomp](https://github.com/RodoLy/HarvestMoonAnimalParadeRecomp))
and the *Magical Melody* recompilation ([HMMMGC](https://github.com/RodoLy/hmmmgc)).

**This repository contains no game data.** You need your own disc:
`Rune Factory: Frontier (USA)`, ID `RUFEMV`, revision 0
(`sys/main.dol` SHA-1 `a6b300b1534efffa687ab2d47302b7df424b435b`).

> [!WARNING]
> **Early work in progress.** The first build compiles and boots to
> graphics initialisation (all 76 static constructors execute); it is
> not playable yet. See [docs/BUILDING-WINDOWS.md](docs/BUILDING-WINDOWS.md).

## Status

| Phase | State |
|---|---|
| 1. Dump & identify disc | ✅ RUFEMV (USA), revision 0, IOS33 |
| 2. Analysis (REA + Ghidra) | ✅ 12,817 functions, RVL SDK 2007–2008 |
| 3. Template adaptation | ✅ map + address tables + first build boots to graphics init |
| 4. Incremental fixes | 🔄 title screen on a real GPU, then graphics, audio, input, save |

- Function map: **15,727 functions** (`config/RUFEMV/symbols.txt`), all 7,339
  `extabindex` entries agree, no overlaps.
- **1,627 named SDK functions** (signature database + Mario Kart Wii map).
- WiiCompiled map: `wiicompiled/RUFEMV-MAP.txt` (15,767 functions).
- Native address tables: `wiicompiled/RUFEMV-*-addresses.txt` —
  108 of 122 relevant rows proven, plus runtime slots where the native
  code needs an address this game does not have (marked as such).

## Layout

- `config/RUFEMV/symbols.txt` — the function map (decomp-toolkit syntax)
- `wiicompiled/RUFEMV.yml` — WiiCompiled translator manifest
- `wiicompiled/RUFEMV-MAP.txt` — function map in WiiCompiled format
- `wiicompiled/RUFEMV-*-addresses.txt` — where this game keeps what
  WiiCompiled's native code looks for at Mario Kart Wii's addresses
- `tools/` — analysis tools (from the Animal Parade / Magical Melody
  recompilations, GPL-3.0)

## Regenerating the map

Put your extracted disc at `orig/RUFEMV/` (so `orig/RUFEMV/sys/main.dol`
exists), then:

```sh
pip install capstone
python3 tools/analyze.py        # writes config/RUFEMV/symbols.txt
python3 tools/sdk_signatures.py --database /path/to/totaldb.dsy --apply
python3 tools/export_wiicompiled_map.py
```

`totaldb.dsy` is Dolphin's signature database (GPL-2.0-or-later, not included
here). `orig/` is git-ignored: your disc data never enters this repository.

## License

GPL-3.0, see [LICENSE](LICENSE). *Rune Factory: Frontier* is a trademark of
Marvelous Inc. This project is not affiliated with or endorsed by Marvelous
or Nintendo.
