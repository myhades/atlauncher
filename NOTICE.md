# Third-party notices

| Component | Where | License |
| --------- | ----- | ------- |
| [Inter](https://github.com/rsms/inter) 4.1 by Rasmus Andersson | `app/fonts/` | SIL Open Font License 1.1, [assets/licenses/Inter-OFL.txt](assets/licenses/Inter-OFL.txt) |
| [Unicode CLDR](https://cldr.unicode.org/) localized territory names | `app/Regions.js` | [Unicode License v3](assets/licenses/Unicode-v3.txt) |
| [Lucide](https://lucide.dev) 1.61 icons | `assets/lucide/`, rendered glyphs in `app/glyphs/`, and the default Settings tile in `app/icons/atlauncher.settings.png` | ISC, [assets/licenses/Lucide-ISC.txt](assets/licenses/Lucide-ISC.txt) |

This product uses the TMDB API but is not endorsed or certified by TMDB. Show data and images come from TMDB at run
time with the user's own API key and are not bundled.

The Top Shelf splashes in `app/art/` show the logos of the apps they stand for (Netflix, Prime Video, Disney+, Hulu,
Apple TV, YouTube, Max, Peacock, Apple Music, Xbox); those names and logos are trademarks of their owners and are used
only to identify each app. App Store icons are downloaded by the user's TV at run time and are not bundled. SF Pro and
SF Symbols are never bundled: ATLauncher only lists the codepoints of the symbols it uses, drawn from a copy of SF Pro
the user installs.

Qt and QtQuick are provided by the TV's firmware and are not distributed with ATLauncher.

## Asset inventory for this fork

| Asset | Repository and package |
| ----- | ---------------------- |
| Home Screen Settings tile | The default gear is rendered from `assets/lucide/settings.svg` by `scripts/render-assets.py`. A personal tile can override it at `/var/lib/atlauncher/custom/icons/com.ratelimits.atlauncher.png` on the TV. |
| Navigation sounds | The importer, player source and webOS plugin are included. The five optional focus and navigation recordings are supplied locally. See the [sound pack instructions](docs/dev-lg.md#navigation-sounds). |
| Settings device illustration and default profile avatar | `app/icons/settings-apple-mark.png` is the Apple mark used in the device illustration. `app/icons/profile-avatar.png` is a user-supplied image. Both are tracked separately from the Lucide artwork. This repository has no recorded redistribution license for either PNG. |
| Personal artwork, fonts and preview data | Custom tiles and layers, poster and title caches, private fonts, API keys and device snapshots stay outside version control. The desktop preview reads its copies from `.preview/`. |
