# Lyrics Native experiment

This branch compares the released AppleScript bridge with direct Apple Events for Chrome. Both use the same JavaScript to read YouTube and YouTube Music. The [stable release](https://github.com/AndreiRStamate/lyricsoverlay/releases/tag/v1.1.1) is unchanged.

## Measure on macOS 13 or later

Use Xcode command line tools. Quit Lyrics first. Leave malloc stack logging off for comparable memory readings.

```sh
bash benchmark.sh --setup
bash benchmark.sh --live
```

Setup runs three fresh processes per variant. It compiles AppleScript or constructs native requests with mock responses. It does not measure Chrome playback.

For live testing, play one long YouTube video in Google Chrome. Enable View → Developer → Allow JavaScript from Apple Events and approve Automation when prompted. Keep playback going through both runs. The script builds temporary apps and removes them on exit. Each app polls 50 times after warmup and requires at least 45 decodable responses. Neither fetches lyrics.

Compare median physical footprint in MiB across variants. Delta is the change from the same process before bridge initialization. Peak sample is the largest measurement in the sample window. Repeat to check variability.

## Try the overlay

Run `bash install.sh` to install ~/Applications/Lyrics Native.app separately. Quit the stable app before opening the experiment. Check playback, seeking, track changes, switching tabs and restarting Chrome. Quit Lyrics Native and reopen Lyrics to return to the stable version.
