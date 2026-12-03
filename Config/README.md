# Scan label API secrets

Used by **Debug and Release** via `Pock.xcconfig` → Info.plist keys `PockScanLabelAPIBaseURL` / `PockScanLabelAPISecret`.

| File | Git | Role |
| --- | --- | --- |
| `Pock.xcconfig` | tracked | Empty defaults + `#include?` secrets |
| `PockSecrets.xcconfig.example` | tracked | Template |
| `PockSecrets.xcconfig` | **ignored** | Real base URL + `SCAN_API_SECRET` |

## Local / App Store archive on this Mac

```bash
cp Config/PockSecrets.xcconfig.example Config/PockSecrets.xcconfig
# edit PockSecrets.xcconfig with production values
```

Release archives use the same file — project Debug **and** Release both point at `Pock.xcconfig`.

## CI / Xcode Cloud (prod)

Before `xcodebuild archive`, write the gitignored file from your secret store:

```bash
cat > Config/PockSecrets.xcconfig <<EOF
POCK_SCAN_LABEL_API_BASE_URL = https:/\$()/www.getpock.app
POCK_SCAN_LABEL_API_SECRET = \$SCAN_API_SECRET
EOF
```

Store `SCAN_API_SECRET` in GitHub Actions / Xcode Cloud / Fastlane env — never in the repo.

## Note

The secret is still embedded in the IPA Info.plist at build time (readable if someone unpacks the app). Keeping it out of git is the goal here; long-term auth should move to Plus entitlement / short-lived tokens per `scan-label-api.md`.
