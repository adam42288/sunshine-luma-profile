# luma-profile.ps1: switch Starfield Luma's HDR brightness to match the screen you're streaming to with Sunshine.
#
# Sunshine runs "stream" when a stream starts and "desk" when the streamed app quits (global_prep_cmd in sunshine.conf).
# "stream" picks a profile from the client's exact mode (SUNSHINE_CLIENT_WIDTH x SUNSHINE_CLIENT_HEIGHT); a mode not
# listed in $modes leaves Luma as is. Only the three brightness keys in Luma.toml change.
#
# Luma reads Luma.toml when Starfield starts, and Starfield writes it back when it exits. So a switch requested while
# Starfield is running is deferred: a hidden waiter (mode "apply-after-exit") applies it once Starfield has exited.
# Only the newest request's waiter applies; an older waiter that finds its id replaced in the pending file exits
# without writing.
#
# Never fails: a non-zero exit from a Sunshine prep command aborts the stream, and brightness must never block one.
# Errors go to luma-profile.log next to this script.
param([string]$Mode, [string]$Name, [string]$Id)

# ---- Configure these for your setup -------------------------------------------------------------------------------
$toml = 'C:\Program Files (x86)\Steam\steamapps\common\Starfield\Data\SFSE\Plugins\Luma.toml'
# Brightness per screen, in nits. Use each display's real peak (its EDID or a review measurement).
$targets = @{
  desk = @{ PeakBrightness = 1000; GamePaperWhite = 203; UIPaperWhite = 203 }  # the PC's own monitor; applied when a stream ends
  tv   = @{ PeakBrightness = 1500; GamePaperWhite = 203; UIPaperWhite = 203 }  # a 4K HDR TV
  hand = @{ PeakBrightness = 400;  GamePaperWhite = 203; UIPaperWhite = 203 }  # a handheld OLED
}
# Client modes exactly as Moonlight requests them ("WIDTHxHEIGHT") -> a profile above.
$modes = @{
  '3840x2160' = 'tv'
  '1920x1200' = 'hand'
}
# -------------------------------------------------------------------------------------------------------------------

$log = Join-Path $PSScriptRoot 'luma-profile.log'
function Log($m) { Add-Content -LiteralPath $log -Value ("{0:yyyy-MM-dd HH:mm:ss} {1}" -f (Get-Date), $m) }
trap { Log "error: $_"; exit 0 }
$pending = Join-Path $PSScriptRoot 'luma-profile.pending'

function Apply($target, $why) {
  if (-not (Test-Path -LiteralPath $toml)) { Log "$target skipped: $toml not found"; return }
  if (-not $targets.ContainsKey($target)) { Log "unknown profile '$target'; nothing changed"; return }
  $values = $targets[$target]
  $text = [IO.File]::ReadAllText($toml)
  foreach ($k in $values.Keys) {
    $re = "(?m)^(\s*$k\s*=\s*)[0-9.]+"
    if ($text -notmatch $re) { Log "$target failed: key $k not found in Luma.toml"; return }
    $text = [regex]::Replace($text, $re, "`${1}$($values[$k])")
  }
  [IO.File]::WriteAllText("$toml.tmp", $text)   # write beside it, then replace, so an interrupted write can't corrupt Luma.toml
  Move-Item -LiteralPath "$toml.tmp" -Destination $toml -Force
  Log ((("{0} applied ({1}): " -f $target, $why)) + (($values.GetEnumerator() | Sort-Object Key | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join ', '))
}

if ($Mode -eq 'apply-after-exit') {
  Log "waiter started for deferred $Name"
  # Wait until Starfield has been closed for 5 s (its own Luma.toml write on exit is done); a quick relaunch restarts the wait.
  do { Wait-Process -Name Starfield -ErrorAction SilentlyContinue; Start-Sleep 5 } while (Get-Process Starfield -ErrorAction SilentlyContinue)
  if ((Get-Content -LiteralPath $pending -ErrorAction SilentlyContinue) -ne $Id) { Log "deferred $Name dropped: a newer request replaced it"; exit 0 }
  Remove-Item -LiteralPath $pending -ErrorAction SilentlyContinue
  Apply $Name 'deferred until Starfield exited'
  exit 0
}
if ($Mode -notin 'stream', 'desk') { Log "unknown mode '$Mode'; nothing changed"; exit 0 }

$client = "$env:SUNSHINE_CLIENT_WIDTH" + 'x' + "$env:SUNSHINE_CLIENT_HEIGHT"
$target = if ($Mode -eq 'desk') { 'desk' } else { $modes[$client] }
if (-not $target) { Log "stream at $client has no profile; Luma left as is"; exit 0 }
# Any older deferred request is now stale, whatever happens next.
$newId = [guid]::NewGuid().ToString()
if (Get-Process Starfield -ErrorAction SilentlyContinue) {
  Set-Content -LiteralPath $pending -Value $newId
  Start-Process powershell.exe -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", 'apply-after-exit', $target, $newId
  Log "$target deferred (client $client): Starfield is running; applies when it exits"
  exit 0
}
Remove-Item -LiteralPath $pending -ErrorAction SilentlyContinue
Apply $target "client $client"

