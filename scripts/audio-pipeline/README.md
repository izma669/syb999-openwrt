# Snapcast audio pipeline

Server-side resampling + mixing for Snapcast.

```text
Owntone / AirPlay / DLNA
→ per-input resample to one fixed format
→ amix
→ /tmp/snapfifo_pipeline
→ Snapserver single stream "default"
```

## Files

Install to:

```text
/usr/bin/audio_pipeline.sh
/etc/init.d/audio_pipeline
/etc/config/audio_pipeline
/usr/lib/lua/luci/controller/audio_pipeline.lua
/usr/lib/lua/luci/model/cbi/audio_pipeline.lua
```

Access:

```text
LuCI → 服务 → 音频处理
```

## Inputs

Configured in `/etc/config/audio_pipeline`:

```text
owntone_path=/tmp/snapfifo
airplay_path=/tmp/snapfifo_airplay
dlna_path=/tmp/snapfifo_dlna
```

Each source must be raw S16_LE stereo at the configured input rate.
Missing/disabled sources are simply not opened.

## Resampler

The current implementation uses FFmpeg's `aresample` with a large filter
window. FFmpeg on this build does not include the SoXR engine, so it is not
`soxr` yet. To use SoX VHQ, replace the per-input `aresample` stage with a
`sox ... rate -v` process and feed its output into the mixer.

## Mixer

`amix=inputs=N:duration=longest:normalize=0` (or `normalize=1` from LuCI).

Each input is padded (`apad`), so a stopped source does not terminate the
pipeline.

## Snapserver

When enabled, `apply` replaces `/etc/snapserver.conf` with a single stream:

```ini
source = pipe:///tmp/snapfifo_pipeline?name=default&sampleformat=48000:16:2&codec=pcm
```

and points every group at `default`. A backup of the previous config is kept
at `/etc/snapserver.conf.pre-pipeline`.

When disabled, the backup is restored.

## Build

No OpenWrt package compile is needed; these are shell/LuCI files. FFmpeg and
`jsonfilter` must be installed on the server.
