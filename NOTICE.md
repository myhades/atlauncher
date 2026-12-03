# Third-party notices

| Component | Where | License |
| --------- | ----- | ------- |
| [Inter](https://github.com/rsms/inter) 4.1 by Rasmus Andersson | `app/fonts/` | SIL Open Font License 1.1, [assets/licenses/Inter-OFL.txt](assets/licenses/Inter-OFL.txt) |
| [Unicode CLDR](https://cldr.unicode.org/) localized territory names | `app/Regions.js` | [Unicode License v3](assets/licenses/Unicode-v3.txt) |
| [Lucide](https://lucide.dev) 1.61 icons | `assets/lucide/` and rendered glyphs in `app/glyphs/` | ISC, [assets/licenses/Lucide-ISC.txt](assets/licenses/Lucide-ISC.txt) |

This product uses the TMDB API but is not endorsed or certified by TMDB. Show data and images come from TMDB at run
time with the user's own API key and are not bundled.

The Top Shelf splashes in `app/art/` show the logos of the apps they stand for (Netflix, Prime Video, Disney+, Hulu,
Apple TV, YouTube, Max, Peacock, Apple Music, Xbox); those names and logos are trademarks of their owners and are used
only to identify each app. App Store icons are downloaded by the user's TV at run time and are not bundled.

Qt and QtQuick are provided by the TV's firmware and are not distributed with ATLauncher.

## Asset inventory for this fork

| Asset | Repository and package |
| ----- | ---------------------- |
| Home Screen Settings tile | The supplied 1280 × 768 gear is bundled in `app/icons/atlauncher.settings.png`. |
| Navigation sounds | The five supplied focus and navigation recordings are bundled in `app/sounds/`. |
| Typefaces | SF Pro Display, PingFang SC/TC subsets and Shelf UI SC/TC are in `app/fonts/`. The full desktop PingFang collection is in `assets/fonts/`. |
| Settings device illustration and default profile avatar | `app/icons/settings-apple-mark.png` is the Apple mark used in the device illustration. `app/icons/profile-avatar.png` is a user-supplied image. Both are tracked separately from the Lucide artwork. This repository has no recorded redistribution license for either PNG. |
| Application artwork | [The icon pack index](assets/icon-packs/index.json) lists the tile, layers and brand mark for each application. Each app's files live under `assets/icon-packs/<app-id>/`. Application logos identify their respective services. |
| Film metadata badges | The eight supplied badge images are in `app/media-badges/`. |
| Preview data | Device snapshots, downloaded artwork, and comparison posters stay in `.preview/`. |
