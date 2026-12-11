# snapclient MIPS big-endian build notes

## Artifacts in this directory

- `files/snapclient`: patched ELF32 MSB MIPS binary
- `patches/100-rate-limit-failed-chunk.patch`: 3 second rate limit for `Failed to get chunk`
- `source/snapcast-0.23.0.tar.xz`: upstream source tarball used for the build

## Target

- arch: `mips_24kc` big-endian
- ABI: musl, interpreter `/lib/ld-musl-mips-sf.so.1`
- OpenWrt 19.07 toolchain: `toolchain-mips_24kc_gcc-7.5.0_musl`
- staging sysroot: `target-mips_24kc_musl`

## Dependencies built into the sysroot

- `alsa-lib`
- `boost` 1.71
- `libsoxr`
- `libvorbisidec` / tremor
- `libatomic`
- `libstdcpp`
- `libgcc`
- musl

The runtime libraries are already bundled by the `snapclient` package; the new binary links the same names.

## Build

Target was temporarily switched to `ar71xx/generic`:

```sh
make toolchain/install
make package/snapcast/prepare
```

Source extracted to:

```text
/home/izma669/snapcast-mips
```

Patch applied with:

```sh
patch -p1 < patches/100-rate-limit-failed-chunk.patch
```

CMake cross build:

```sh
cmake -DCMAKE_TOOLCHAIN_FILE=... \
  -DBUILD_SERVER=OFF -DBUILD_CLIENT=ON \
  -DBUILD_WITH_AVAHI=OFF -DBUILD_WITH_FLAC=OFF \
  -DBUILD_WITH_VORBIS=OFF -DBUILD_WITH_TREMOR=OFF \
  -DBUILD_WITH_OPUS=OFF
make snapclient
```

## Notes

- The MIPS toolchain, sysroot and dependency build trees are large and are not committed here.
- The build tree on the VM was temporarily switched to `ar71xx`; restore the previous `ipq40xx` `.config` before building server firmware again.
- The installed binary keeps the same CLI, init and bundled runtime layout as 0.23.0.
