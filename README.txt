Lyrics for Mac
==============

Updating Lyrics  
-----------------
Quit Lyrics from the music note menu. Extract the new ZIP in Downloads, replacing the older source folder. Run this once.

    bash ~/Downloads/LyricsMac/install.sh --update

The installer verifies the new build before moving the old app to a timestamped .app.backup folder in ~/Applications. To revert, quit the new app, move it aside, then rename that backup to Lyrics.app. Chrome automation permission may be requested again after an update.

Song Info
---------
Open the music note menu and hover over Song Info. Playback and timing continue while either menu is open. Song Info refreshes with Chrome samples. The top section shows Chrome playback and the lower section shows the LRCLIB recording. A positive duration difference means the LRCLIB recording is longer. Copy Song Info copies the metadata and match details, without the lyric text.

One-time setup
--------------
Use macOS 13 or later with Google Chrome and the Swift compiler. If you already compiled the script on this Mac, you should have everything you need.

Stop the old Terminal version with Control-C to avoid two overlays. Extract the ZIP in Downloads and run this once in Terminal.

    bash ~/Downloads/LyricsMac/install.sh

If you extracted it somewhere else, type bash followed by a space, drag install.sh into Terminal and press Return.

The installer builds and tests the source, signs the app locally, installs it in your personal Applications folder and opens it. It needs no administrator privileges. The app is for this Mac and has no Developer ID signature or notarization. No files are installed in Chrome.

Using Lyrics
------------
Look for the music note in the menu bar. There is no Dock icon. Close Terminal and launch Lyrics.app from Finder or Spotlight whenever you like. Game Mode and timing are remembered. The initial setting is 500 ms early with Game Mode off.

Enable View → Developer → Allow JavaScript from Apple Events in Chrome. When prompted, allow Lyrics to control Google Chrome. The app has its own permission, separate from Terminal. To review it, open System Settings → Privacy & Security → Automation.

Lyrics checks Chrome tab URLs and reads YouTube and YouTube Music playback. Title and artist searches go to LRCLIB, including for regular videos that may not be songs. Pause Lyrics stops browser checks and hides the overlay. It does not pause your music. Quit Lyrics exits the app.

Optional startup
----------------
To start automatically, add ~/Applications/Lyrics.app to Open at Login in System Settings. The installer does not change login items.

Troubleshooting
---------------
If the music note is missing, open your home folder in Finder, then Applications → Lyrics. If the menu shows a song but there is no text, LRCLIB may have no matching synced lyrics. To see the debug log, first quit Lyrics from the menu, then run this in Terminal.

    ~/Applications/Lyrics.app/Contents/MacOS/Lyrics -debug

To uninstall, quit Lyrics and move ~/Applications/Lyrics.app to the Trash. The source folder and ZIP are not needed after installation.
