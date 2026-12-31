# Lyrics Overlay

See the current lyric at the top of your Mac screen while YouTube or YouTube Music plays in Google Chrome. The overlay lets clicks pass through, so you can keep working or playing without switching windows.

Lyrics is a native Swift and AppKit menu bar app. It uses [LRCLIB](https://lrclib.net/) for synced lyrics. No browser extension, Homebrew packages, or running terminal are needed after setup.

## Install

**[Download the latest release](https://github.com/AndreiRStamate/lyricsoverlay/releases/latest)** for macOS 13 or later. Choose the universal ZIP for Apple silicon and Intel. Unzip it, quit any older copy, move `Lyrics.app` to Applications, and open it. Look for the music note in the menu bar.

The app is ad-hoc signed and has no Apple notarization. If macOS blocks launch, you can build it locally instead. See steps 3 and 4 below for Chrome setup with either installation method.

### Build from source

You need macOS 13 or later, Google Chrome, and Apple's Swift compiler. If you don't have the Xcode Command Line Tools, run `xcode-select --install` in Terminal and finish that installation first.

1. [Download the source ZIP](https://github.com/AndreiRStamate/lyricsoverlay/archive/refs/heads/main.zip) and extract it in Downloads.
2. Open Terminal and run the following command.

   ```bash
   bash ~/Downloads/lyricsoverlay-main/install.sh
   ```

3. In Chrome, enable **View → Developer → Allow JavaScript from Apple Events**.
4. Play a song on YouTube or YouTube Music. Allow Lyrics to control Google Chrome when macOS asks.

The installer builds and tests the source, signs the app locally, and opens `~/Applications/Lyrics.app`. You can close Terminal. Look for the music note in the menu bar. Launch Lyrics again from Finder or Spotlight.

If the folder name differs, type `bash` followed by a space in Terminal, drag `install.sh` into the window, and press Return.

## Menu controls

| Choose | What happens |
| --- | --- |
| Song Info | Compare the playing track with the selected LRCLIB recording. Check the album, record ID, duration difference and match status. |
| Copy Song Info | Copy the metadata and match details from the Song Info submenu. |
| Show Lyrics Early | Set the lead from 0 to 1 second. The default is 500 ms. |
| Game Mode | Raise the overlay above more windows. For games that still cover it, try borderless mode. |
| Pause Lyrics | Hide the overlay and stop checking Chrome. Music keeps playing. |
| Quit Lyrics | Exit the app. |

Lyrics remembers Game Mode and timing. To launch automatically, add Lyrics to **Open at Login** in System Settings.

## Privacy and permissions

Lyrics reads Chrome tab URLs to find YouTube playback. It runs JavaScript on matching pages to read the current title, artist and playback timing. It sends title and artist searches to LRCLIB. Ordinary YouTube videos can also trigger a search.

Chrome's Apple Events setting allows other apps with automation access to run JavaScript in Chrome. Review access in **System Settings → Privacy & Security → Automation**. The build is locally signed and has no Apple notarization.

## Troubleshooting

- **No lyrics appear.** Check **Song Info**. Lyrics requires synced timestamps, matching artist and title after normalization, and a recording duration less than eight seconds away from the video length. Intros, remixes and featured artists can prevent a match.
- **The wrong track appears.** Pause other playing YouTube tabs. Check the video and recording IDs in **Song Info**.
- **Chrome access was denied.** Review Automation permissions and Chrome's Apple Events setting. Terminal and the installed app have separate permissions.

For diagnostic logs, quit Lyrics from the menu and run the app from Terminal.

```bash
~/Applications/Lyrics.app/Contents/MacOS/Lyrics -debug
```

Logs can include video titles and IDs. Review them before sharing.

## Update or uninstall

For a prebuilt app, quit Lyrics and replace it with the new app from Releases. For a local build, quit Lyrics, download the latest source, and use the newly extracted folder. If it is named `lyricsoverlay-main` in Downloads, run the following command.

```bash
bash ~/Downloads/lyricsoverlay-main/install.sh --update
```

The installer verifies the new build before moving the old app to a timestamped `.app.backup` folder in `~/Applications`. To roll back, quit Lyrics, move the new app aside, and rename the backup to `Lyrics.app`. macOS may ask for Chrome permission again.

To uninstall, quit Lyrics and move the installed copy of `Lyrics.app` to the Trash.

## Packaging

Run `bash package.sh` on macOS to build both architectures, verify the extracted app and run its self-tests. The ZIP and SHA-256 checksum go in `dist/`. The script leaves your installed app alone.

For a new release, bump the version and build number in `Info.plist`. Run **Actions → Package Lyrics → Run workflow** on `main` and select **Publish**. A push changing a build input on `main` also publishes when its entire head commit message matches `Release vX.Y.Z` for the version in the plist. Other build runs only upload a test artifact.

## Performance

In one informal Apple silicon test of an earlier command-line build, the Lyrics process used about 0.8% CPU during playback and 0.2% with YouTube idle. Its memory footprint went from 24.3 MB to 25.8 MB over an hour. These observations exclude Chrome's resource use. The current menu bar build has not been benchmarked separately.

## License

[MIT](LICENSE) covers the app source. Lyrics retrieved from LRCLIB are outside this license.
