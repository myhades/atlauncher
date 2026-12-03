# LG development checkout

Development on this fork takes place on `main`. It includes Home Chooser registration and a configurable Top Shelf (one to ten posters per provider, four by default). The [asset inventory](../NOTICE.md#asset-inventory-for-this-fork) lists the bundled and locally supplied artwork and audio.

## Preview on Windows

Open `preview.cmd` from the repository root. It runs the working tree's QML using a private copy of the TV's layout, settings, artwork, fonts and cached recommendations. The fullscreen preview fits a 16:9 picture up to 2560 × 1440 physical pixels. Use the arrow keys to move, Enter to select, hold Enter for the app menu and Esc to go back. F5 reloads your edits and returns to the focused app. F11 switches between fullscreen and a window.

Initial setup requires Python 3.12+, uv and the Git setting `atlauncher.tv` (for example, `git config --local atlauncher.tv root@YOUR_TV`). To refresh the snapshot:

    python scripts/sync-preview.py

Sync reads the TV and downloads the images referenced by its recommendation cache. After the first setup, the preview runs offline. Local layout and settings changes persist within each snapshot. A new sync starts from the TV's current settings. Private data under .preview stays outside Git and the IPK.

## Check the finished change on webOS

### Navigation sounds

Run `python scripts/navigation_sounds.py path/to/sounds.zip` with FFmpeg on PATH. The preview loads the five stereo WAV files from `.preview/custom/sounds/`. To use the same pack on the TV, copy those five files to `/var/lib/atlauncher/custom/sounds/`. This directory survives launcher updates. Syncing a snapshot also copies the installed sound pack for offline previews. A launcher without a sound pack runs silently.

### Runtime files

The preview and TV use SDL2_mixer on a worker thread, with one stereo output and preloaded samples. Six voices handle focus and four handle navigation. Each accepted movement starts a one-shot on a free voice. A full group skips the new cue and lets audible tails finish. After focus leaves the launcher for 1.2 seconds, the worker releases the output device.

Faster focus changes have a quieter onset, and focus position controls stereo balance. The local gain curve ranges from −5 dB for intervals up to 65 ms to the authored level at 420 ms. Events closer than 45 ms are coalesced by discarding the extra onset. Navigation cues use the authored stereo balance. Apple documents the speed and location behavior in [Focus Interaction in tvOS 11, slide 40](https://devstreaming-cdn.apple.com/videos/wwdc/2017/224sn8vw625k1e86/224/224_focus_interaction_in_tvos_11.pdf#page=40).

The bundled `app/audio/libnavigationaudio.so` targets the LG's 32-bit ARM soft-float Qt 5.12 runtime. To rebuild with a matching target SDK, run its qmake on `native/navigation-audio/navigationaudio.pro` and run make in the project directory. It dynamically links the firmware's SDL2, SDL2_mixer and Qt. Deploying `NavigationSoundBank.qml` also stages the corresponding plugin binary and its qmldir.

Use the LG for hardware performance, remote input and webOS service actions. Deploy the changed runtime files together, for example:

    python scripts/dev.py deploy Backdrop.qml SceneLayer.qml

The command backs up the replaced files under /var/lib/atlauncher/backups/qml-*, reopens ATLauncher and checks the foreground application.

## Build an installable package

    python scripts/dev.py build

Requires Python, Git, Node.js and npm on the laptop. The first build downloads the pinned LG CLI. Output is in dist/. Use git add for new app assets before packaging. Local keys, preview.qml, user fonts and on-TV settings are excluded. The package uses the installed application's ID and version. Installing a full IPK can replace its QML service registration. For animation edits use the deploy command above.

## Interface language

General → Language & Region → Language follows the TV by default. English, German, Simplified Chinese and Traditional Chinese are available. Top Shelf uses the launcher language and the region selected under General. Its display settings are grouped under Apps. Translate launcher strings in `app/Messages.js` and keep application IDs, names and user-entered text as data.

The TV looks for optional private Chinese typefaces under `/var/lib/atlauncher/fonts/`. Use the TrueType outlines this webOS Qt renderer supports. Filenames are `PingFangSC-Regular.ttf`, `PingFangSC-Medium.ttf`, `PingFangSC-Semibold.ttf` and the corresponding three `PingFangTC` files. The local install uses subsets containing the launcher strings. New Chinese text may need additional glyphs. The device and private preview snapshot hold these files outside the IPK.

For multilingual poster titles on Windows, place a locally supplied full PingFang collection at `.preview/fonts/PingFang.ttc`. The preview registers it for the current process across snapshots. Without it, the preview uses the private font files captured from the TV.
