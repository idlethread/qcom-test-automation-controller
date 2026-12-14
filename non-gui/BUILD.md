# Build Guide — non-gui/ (Qt-free subtree)

This subtree has **no Qt dependency**. It produces:

| Target | Type | Description |
|--------|------|-------------|
| `qtac-core` | static lib | Qt-free device communication core |
| `TACDev` | shared lib (DLL/SO) | C API wrapper over qtac-core |
| `taccl` | executable | Qt-free CLI for TACDev |
| `FTDICheck` | executable (Windows only) | FTDI driver validation tool |
| Test executables | executables | Unit and integration tests |

---

## Prerequisites (Windows)

| Tool | Version | Notes |
|------|---------|-------|
| Visual Studio Build Tools | 2022 | MSVC x64 toolchain (`cl.exe`) |
| CMake | 3.22+ | Must be on `PATH` |
| Ninja | any | Must be on `PATH` |
| FTDI CDM driver SDK | 2.12.36+ | Auto-bootstrapped at configure time |

## Prerequisites (Linux)

| Tool | Version | Notes |
|------|---------|-------|
| GCC | 7+ | C++11 support required |
| CMake | 3.22+ | Must be on `PATH` |
| Ninja | any | Install via `sudo apt install ninja-build` |
| libudev-dev | any | `sudo apt install libudev-dev` (required for hidapi) |

## Prerequisites (macOS)

| Tool | Version | Notes |
|------|---------|-------|
| Xcode command line tools | any | Provides clang, IOKit and CoreFoundation |
| CMake | 3.22+ | Must be on `PATH` |
| Ninja | any | `brew install ninja` |
| FTDI D2XX library | 1.4+ | **Not** auto-bootstrapped — see below |

> macOS support has not been run on a Mac. The platform conditionals are in
> place (Mach-O rpaths, libserialport's `macosx.c` backend,
> IOKit/CoreFoundation, no `libdl`, `_NSGetExecutablePath()` for the
> device-list search, D2XX device enumeration shared with Windows), and the
> sources build warning-clean under clang with `-Werror` — but on Linux, which
> cannot catch Darwin-only header or link problems. Treat the first real build
> as a bring-up exercise rather than a supported configuration.

---

## Build (Windows)

```powershell
call "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat"

cmake -S non-gui -B build/non-gui -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build/non-gui
```

Outputs land in `non-gui/__Builds/x64/Release/bin/` and `lib/`.

## Build (Linux)

```bash
cmake -S non-gui -B build/non-gui -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build/non-gui
```

Outputs land in `non-gui/__Builds/Linux/Release/bin/` and `lib/`.

## Build (macOS)

```bash
cmake -S non-gui -B build/non-gui -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build/non-gui
```

Outputs land in `non-gui/__Builds/macOS/Release/bin/` and `lib/`.

Configure fails until the FTDI library can be found (next section).

---

## FTDI Bootstrap

On Windows and Linux the FTDI `ftd2xx` library is downloaded and extracted
automatically during `cmake` configure. On first configure, CMake fetches the
CDM driver archive and places `ftd2xx.lib` / `ftd2xx.dll` under
`__Builds\x64\` (Windows) or `__Builds\Linux\` (Linux).

If your machine has no internet access, manually place the archive at
`third-party\CDM-v2.12.36.4-WHQL-Certified.zip` before running cmake.

The download-and-stage pipeline lives in `non-gui/cmake/FtdiBootstrap.cmake`,
`include()`d from `non-gui/CMakeLists.txt` on those two platforms only.

### macOS is manual

FTDI publishes the macOS D2XX driver as a `.dmg` disk image rather than as a
tarball at a stable URL, so there is nothing for the bootstrap to fetch.
Instead CMake runs `find_library()` over, in order,
`__Builds/macOS/{Release,Debug}/lib`, `third-party/`, `/opt/homebrew/lib` and
`/usr/local/lib`, accepting either the dylib or a static archive. To supply a
copy from the official image:

```bash
hdiutil attach -nobrowse -readonly D2XX1.4.36.dmg
cp /Volumes/dmg/release/build/libftd2xx.dylib third-party/
hdiutil detach /Volumes/dmg
```

Or point cmake straight at an existing copy, bypassing the search entirely:

```bash
cmake -S non-gui -B build/non-gui -DFTD2XX_LIBRARY=/path/to/libftd2xx.dylib
```

Configure fails with these instructions if nothing is found. Note that a
`.dylib` resolved this way is a runtime dependency of the built binaries — keep
it where the linker found it, or re-sign/relocate it yourself.

FTDI hardware support cannot currently be switched off instead:
`-DQTAC_BUILD_FTDI=OFF` does not produce a working build on any platform,
because the TAC Lite transport (which is FTDI-only) is reachable from the
drive-thread factory, the `.tcnf` loader and the `test_coders_commands` unit
test, none of which are conditional.

---

## Project Structure

```
non-gui/
├── CMakeLists.txt              entry point (no Qt)
├── library/                    qtac-core Qt-free static lib
├── tacdev/                     TACDev shared lib (C API)
├── test/                       unit + integration tests
└── tools/
    ├── taccl/                  Qt-free CLI tool
    ├── update-device-list/     devicelist.json generator
    └── ftdi-check/             FTDI driver validation (Windows)
```

---

## Running Tests

### Non-hardware tests (no device required)

```bash
# Linux
cd build/non-gui
./test_bytearray
./test_coders_commands
./test_containers
./test_platform_configs
./test_signal
./test_string
./test_stringutils
```

```bat
rem Windows
cd build\non-gui
test_bytearray.exe
test_coders_commands.exe
test_containers.exe
test_platform_configs.exe
test_signal.exe
test_string.exe
test_stringutils.exe
```

### Hardware integration tests (device must be connected)

```bash
./test_hardware_ftdi    # requires a TACLite (FTDI) device
./test_hardware_psoc    # requires a PSoC TAC device
./test_tacdev_api       # requires any supported TAC device
```

---

## TACDev.dll — Consumer Files

| File | Location after build |
|------|---------------------|
| `TACDev.dll` | `non-gui/__Builds/x64/Release/bin/TACDev.dll` |
| `TACDev.lib` | `non-gui/__Builds/x64/Release/lib/TACDev.lib` |
| `TACDev.h` | `non-gui/tacdev/TACDev.h` |
| `ftd2xx.dll` | copy from `__Builds/x64/Release/bin/` |
| `devicelist.json` | `configurations/devicelist.json` |
| `*.tcnf` | `configurations/*.tcnf` |

---

## Troubleshooting

| Symptom | Likely cause | Fix |
|---------|-------------|-----|
| `ftd2xx.lib not found` | Bootstrap failed or no internet | Pre-place archive at `third-party/CDM-v2.12.36.4-WHQL-Certified.zip` |
| `cl.exe` not found | MSVC env not loaded | Run `vcvars64.bat` first |
| `libudev not found` | Missing dev headers | `sudo apt install libudev-dev` |
| hidapi not found | FetchContent network issue | Ensure internet access during first configure |
| Permission denied on device (Linux) | Missing udev rules | Copy rules from `udev-rules/` to `/etc/udev/rules.d/` |
| `No FTDI D2XX library found for macOS` | Nothing to download for Darwin, and `find_library()` came up empty | Stage `libftd2xx.dylib` from the `.dmg`, or pass `-DFTD2XX_LIBRARY=` — see *FTDI Bootstrap* above |
| Warnings become errors on macOS | `qtac-core` is compiled `-Werror`, and clang warns where GCC does not | Fix the warning, or drop `-Werror` from `QTAC_CORE_CXX_FLAGS` in `library/cmake/QtacCommon.cmake` while bringing the platform up |
