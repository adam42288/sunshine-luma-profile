# sunshine-luma-profile

Streaming Starfield with [Luma](https://github.com/EndlesslyFlowering/Starfield-Luma) HDR from a Windows PC to several screens? Each one needs its own HDR peak brightness: a 400-nit handheld OLED, a 1,500-nit TV, the PC's own monitor. This script is a [Sunshine](https://github.com/LizardByte/Sunshine) prep command that switches Luma's brightness to the screen that's streaming, and switches it back when the stream ends.

## How it works

- Sunshine runs it with `stream` when a stream starts and `desk` when the streamed app quits. Quit the app from Moonlight (not just disconnect) to switch back to the desk profile.
- `stream` picks a profile from the client's exact mode: `SUNSHINE_CLIENT_WIDTH` x `SUNSHINE_CLIENT_HEIGHT`, as Moonlight requests it. An unlisted mode leaves Luma alone.
- It changes only `PeakBrightness`, `GamePaperWhite` and `UIPaperWhite` in `Luma.toml`.
- **Starfield already running:** Luma reads `Luma.toml` at launch, and Starfield writes it back on exit. A switch requested while Starfield runs is therefore deferred: a hidden waiter applies it after Starfield exits, and a relaunch within a few seconds restarts the wait. Only the newest request is applied.
- **It never blocks a stream.** A prep command that exits non-zero makes Sunshine abort the launch ("Failed to start the specified application"), so the script always exits 0. Errors go to `luma-profile.log` next to it.

## Setup

1. Copy `luma-profile.ps1` to a permanent folder your account can write to, e.g. `C:\Tools\luma-profile\` (its log and pending file live beside it).
2. Edit the block at the top:
   - `$toml`: your `Starfield\Data\SFSE\Plugins\Luma.toml`.
   - `$targets`: brightness per screen. `desk` is applied when a stream ends.
   - `$modes`: which client mode gets which profile. Use the exact resolution each Moonlight client requests.
3. In `sunshine.conf`, add the prep command, then restart Sunshine: it reads its config only at startup. The doubled backslashes are JSON escaping; in the web UI (Configuration → General → Command Preparations) type single backslashes.
   ```
   global_prep_cmd = [{"do":"powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\\Tools\\luma-profile\\luma-profile.ps1 stream","undo":"powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\\Tools\\luma-profile\\luma-profile.ps1 desk","elevated":false}]
   ```
4. Start a stream, then launch Starfield, and check `luma-profile.log`.

## Notes

- Start Starfield after the stream connects. That way the profile is in place before Luma reads it.
- The deferred waiter runs as a separate hidden process. If your Sunshine setup kills child processes when a prep command finishes, the log shows a deferred request but no "waiter started" line. Launch the waiter as a one-shot scheduled task instead.
- The same pattern works for any game whose HDR settings live in a text file: change `$toml`, the keys and the process name.

## License

MIT
