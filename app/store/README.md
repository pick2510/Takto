# App Store listing

Material for the App Store Connect page of Takto (iPhone only).

| Field | Where |
|---|---|
| Subtitle, promotional text, keywords, description, "What's New" | `metadata/<language>.md`, one section each |
| Screenshots, 6.9" iPhone (1320 × 2868) | `screenshots/<language>/`, in order |
| Privacy policy URL | https://pick2510.github.io/Takto/privacy.html (from `web/privacy.html`) |
| Support URL | https://github.com/pick2510/Takto |
| Category | Navigation (secondary: Travel) |

The screenshots come from the sample data of the golden tests (14 Dec 2026, 08:00). After UI changes:

```sh
flutter test test/store_screenshots_test.dart --run-skipped --update-goldens
```

Roboto stands in for Apple's system font there; screenshots taken on a phone look slightly different.

App Privacy answers: location is used for app functionality, not linked to the user, not used for tracking;
no other data is collected (favourites and settings stay on the device; the proxy keeps no logs).
