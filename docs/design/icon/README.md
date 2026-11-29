# App icon

The SVG files here are the sources. The images in the platform folders are
rendered from them. After changing a source, render its images again at the same
sizes.

| Source | Used for |
|---|---|
| `icon.svg` | iOS, above 48 px |
| `icon-small.svg` | iOS, up to 48 px |
| `icon-rounded.svg` | Android before 8.0 and Windows, above 48 px |
| `icon-rounded-small.svg` | Android before 8.0 and Windows, up to 48 px |
| `android-foreground.svg` | Android adaptive icon |
| `android-monochrome.svg` | Android themed icon |
| `logo.svg`, `logo-mono.svg` | The mark alone, for documents |

- The small versions leave out the bark lines and the buckle centers.
- iOS images must not have transparency.
- Android layers are 108 dp, with the artwork inside the central 66 dp circle.
  Their background color is in `android/app/src/main/res/values/colors.xml`.
- `test/platform/app_icon_test.dart` checks sizes, transparency and the safe zone.
