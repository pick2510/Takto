# App Store listing

Material for the App Store Connect page of Takto (iPhone and iPad).

| Field | Where |
|---|---|
| Name, subtitle, promotional text, keywords, description, "What's New" | `metadata/<language>.md`, one section each |
| Screenshots, 6.9" iPhone (1320 × 2868) | `screenshots/<language>/`, in order |
| Screenshots, 13" iPad on its side (2752 × 2064) | `screenshots/<language>/ipad/`, in order |
| Privacy policy URL | https://pick2510.github.io/Takto/privacy.html (from `web/privacy.html`) |
| Support URL | https://github.com/pick2510/Takto |
| Category | Navigation (secondary: Travel) |
| App Review notes | `review_notes.md` |

The screenshots come from the sample data of the golden tests (14 Dec 2026, 08:00). After UI changes:

```sh
flutter test test/store_screenshots_test.dart --run-skipped --update-goldens
```

Roboto stands in for Apple's system font there; screenshots taken on a phone look slightly different.

App Privacy answers: location is used for app functionality, not linked to the user, not used for tracking;
no other data is collected (favourites and settings stay on the device; the proxy keeps no logs).

## Upload

The GitHub workflow "Store listing" (`.github/workflows/store-listing.yml`, started by hand) uploads the texts and
screenshots to App Store Connect with fastlane deliver and the TestFlight API key. It does not upload a build.
With "submit" ticked and a build number (the TestFlight run number) it attaches that build and submits the version
for review; release after approval stays manual. "What's New" goes up only when ticked: App Store Connect refuses it for the first
version. To check the result before: `python3 app/store/to_fastlane.py /tmp/listing` writes what would be uploaded.

App Privacy, the EU trader status and content rights are not in the API: set them on the website.
