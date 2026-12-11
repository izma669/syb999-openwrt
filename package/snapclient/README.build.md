# snapclient 0.23 MIPS big-endian (patched)

Built for the Pisen WPR003N client.

## Target

- arch: `mips_24kc` (big-endian, ELF32 MSB)
- OpenWrt: 19.07 musl toolchain
- binary: `files/snapclient`
- interpreter: `/lib/ld-musl-mips-sf.so.1` (bundled by this package)
- dynamic deps: `libatomic`, `libasound`, `libsoxr`, `libstdc++`, `libgcc_s`, musl

## Patch

`patches/100-rate-limit-failed-chunk.patch`

`client/player/alsa_player.cpp`:

- normal: no repeated `Failed to get chunk`
- no stream: at most one log per 3 seconds

## Build summary

- source: `snapcast 0.23.0`
- toolchain: `toolchain-mips_24kc_gcc-7.5.0_musl`
- staging: `target-mips_24kc_musl`
- deps: `alsa-lib`, `boost`, `libsoxr`, `libvorbisidec`, `libatomic`, `libstdcpp`
- CMake options: `BUILD_SERVER=OFF`, `BUILD_CLIENT=ON`, `BUILD_WITH_AVAHI=OFF`

The toolchain/source tree is not committed here; only the resulting binary, patch and build notes are kept in this package.
