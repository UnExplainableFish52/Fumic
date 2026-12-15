# Music energy analysis

The Windows visualizer uses a separate handle from the existing `libmpv-2.dll`.
It decodes the requested region at normal speed and fixed unity volume into a
nonblocking local named pipe. It never opens an audio device.
The audible media_kit player, its volume, speed, queue and filters are unchanged.

`pcm_analysis_worker.dart` runs FFI, pipe reads and statistics in a worker isolate.
It forces 48 kHz stereo float PCM and emits RMS, peak and positive changes from
a slower RMS envelope every 10 ms. Channel powers are combined without phase
cancellation. Later segments include 300 ms of pre-roll for transient context.
Cancellation yields between bounded reads, closes the pipe before joining native
threads, and discards obsolete results. Jobs time out after 15 seconds.

For Neon Ring, `MusicEnergyService` requests 30-second regions and keeps eight
segments in memory and at most 256 segment files
(about 9 MB of feature payload). Disk entries are identified by path, file size,
modification time and analysis version. Cache writes are atomic; invalid entries
are regenerated. Unsupported files and failures give zero energy. Pausing,
buffering, hiding or disposing the visualizer cancels pending analysis. Playback
is never delayed for analysis. A cold seek may briefly show a resting visualizer.

The visual clock follows the audible player's position, with short wall-clock
extrapolation scaled by playback speed. Large discontinuities reset visual
envelopes. Features remain in source-media time, and transient maxima between
frames prevent narrow pulses being skipped at high playback rates. This is
source energy, not a measurement after playback DSP/time stretching.

CustomPainter, ring geometry, particle behavior and artwork are preserved. The
new amplitude frame generator retains procedural shapes but removes scheduled
beats/drops. Its legacy bass/mid/high fields are different envelopes of the same
overall amplitude. Intensity controls visual gain only. Volume does not gate
animation. The old fake generator and older file-analysis widget remain for
compatibility; neither supplies the active visualizer.

## Spectrum

Spectrum reuses the source decoder and playback clock, with a separate request
mode that performs a 2,048-point Hann-windowed FFT. It starts decoding near the
current source position, delivers the first usable frame immediately, then sends
small batches. At most two eight-second regions are cached in RAM. Both screen
edges use the same frame. Spectrum does not write an analysis cache to disk.

## Validation

`flutter test --no-pub test/pcm_analysis_worker_test.dart` loads the real bundled
DLL when present. It checks silence, quiet/loud RMS, anti-phase stereo, exact WAV
offsets, cancellation and compressed seek alignment using `Fumic_PV.mp4` when
available. Missing native binaries skip that test; ordinary unit tests do not
constitute native validation. Clock tests cover pause, buffering, speed, seeks
and looping. Energy tests cover zero-volume reactivity and silence.

For additional formats and decode latency, without opening speakers:

```powershell
dart run tool/probe_music_energy.dart build/windows/x64/runner/Release/libmpv-2.dll path/to/music.flac
```

To compare native worker latency across profiles, pass the same start and
duration followed by an analysis rate of 0 for Neon Ring energy, or 15, 25, or
40 for Spectrum. For example, use `0 8 25` after the media path to measure eight
seconds from the start at Balanced cadence. The probe reports first-result and
completion latency for the worker process. Use the full-player instructions in
`VISUALIZER_STYLES.md` for application CPU and GPU measurements.

Validate MP3, AAC/M4A, FLAC, ALAC, Ogg/Vorbis, Opus, WMA, AIFF and WAV on actual
files before release. PCM timing has been checked on WAV and the local compressed
fixture; unusual stream start times, gapless metadata and damaged files still
need a broader corpus. Test the installed Microsoft Store package separately:
building and inspecting an unsigned MSIX does not verify installed execution,
certification, perceived synchronization or GPU frame times.
