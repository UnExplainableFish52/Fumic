# Visualizer settings

Open **Settings > Visualizer**. Spectrum is the default for new installations. Continuous bars use real frequency information and can be mirrored or shown at the bottom only. Spectrum supports Equalizer, Rainbow, Cyan, and Purple, plus adjustable height and bar spacing. Its colors are independent of the app theme. Center artwork remains available with effects off.

| Spectrum profile | Presentation cap | Columns | Analysis frames per source second |
| --- | ---: | ---: | ---: |
| Lightweight | 15 FPS | 24 | 15 |
| Balanced | 30 FPS | 40 | 25 |
| High | 60 FPS | 64 | 40 |

Performance profiles change cadence and density. Manual combinations display as Custom. Appearance settings are preserved when switching profiles. The application suspends visualization by default when unfocused. Disable that preference for a visible second-monitor window. Minimizing Fumic, leaving the player, pausing, or turning effects off stops visualizer work independently of that preference.

Neon Ring retains its energy-based animation and individual effects settings. Saved enabled Elastic Ring and Minimal Pulse selections migrate to Spectrum. Explicit Off and unrelated settings are preserved. In the full player, **G** cycles the active quality or performance profile. **P** and **Up/Down** adjust particles and visual intensity in Neon Ring.

## Windows performance check

Use the same Windows profile or release build, local track, volume, playback speed, wallpaper, window dimensions, and display scale throughout. Keep desktop activity and the hardware power mode consistent. Start 10 seconds into playback, then sample 60 seconds each with Off, Lightweight, Balanced, and High. Repeat each setting at least twice. Test minimized playback separately. Start from the same timestamp for each pass, and repeat one cold start and one seek for each profile to see short spikes.

Record the Fumic process CPU, GPU engine utilization, and working set. Use the same normalization for every run. To calculate total application CPU as a percentage of the machine's logical processors, run this in a second PowerShell window after starting each scenario.

```powershell
$player = Get-Process fumic | Select-Object -First 1
Start-Sleep -Seconds 5
$clock = [Diagnostics.Stopwatch]::StartNew()
$initialCpu = $player.TotalProcessorTime.TotalSeconds
$peakWorkingSet = $player.WorkingSet64
1..60 | ForEach-Object {
  Start-Sleep -Seconds 1
  $player.Refresh()
  $peakWorkingSet = [math]::Max($peakWorkingSet, $player.WorkingSet64)
}
$busy = $player.TotalProcessorTime.TotalSeconds - $initialCpu
[pscustomobject]@{
  CpuPercent = [math]::Round(100 * $busy / $clock.Elapsed.TotalSeconds / [Environment]::ProcessorCount, 2)
  PeakWorkingSetMiB = [math]::Round($peakWorkingSet / 1MB, 1)
}
```

Use Task Manager or a GPU trace in parallel to record the active engine utilization. If the window needs to remain visible and active, schedule or start the PowerShell sample and return focus to Fumic during the warm-up. Record one-second CPU and GPU samples from before a cold start or seek if you are investigating spikes. Off provides the playback-only comparison. Report the incremental CPU and memory cost of each profile and whether audio stutters or the display visibly lags.

Check pause, resume, rapid seeks, track changes, fullscreen, a short window, and switching between Spectrum and Neon Ring. Verify minimized music keeps playing and restores to the same profile. Check focus loss both with and without the default suspension setting. Repeat on the installed Windows package before a Store submission.
