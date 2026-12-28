# EOCAlert for iPhone

A thin iPhone app for [EOCAlert](https://github.com/EOCAlert/eocalert). It shows the municipality's
own EOCAlert site full screen, so new features arrive with the site, without an app update.

It runs on iPads too. The app is optional: EOCAlert also works in any browser.

## Try it in the Simulator

You need a Mac with Xcode 26 or later.

1. Start EOCAlert on your Mac (`scripts/run.sh` in the `eocalert` repository).
2. Open `EOCAlert.xcodeproj` in Xcode, choose an iPhone simulator, and press **Run**.

In the Simulator, the app opens the site running on your Mac, at `localhost:8000`. If it isn't
running, the app tries the site in its settings instead. If it can't reach that one either, it opens
yours as soon as you start it.

## Settings for your municipality

[`Config/Defaults.xcconfig`](Config/Defaults.xcconfig) holds the site's address, the app's name,
and its bundle ID. To use your own:

1. Copy the `local-ios.example` folder and name the copy `local-ios`.
2. Put your values in `local-ios/Settings.xcconfig`. Any line you leave out keeps its default.
3. Build the app again.

Everything in `local-ios` is yours. Git ignores that folder, so pulling a new version of this
project never changes it. Keep a backup: every update of your app needs the same bundle ID.

## Check your changes

```bash
scripts/shared/check.sh
```

It checks the formatting, builds the app, and runs the tests in the Simulator. GitHub runs the same
script on every pull request.

## Maintainer

EOCAlert is maintained by John Borchert (john@johnborchert.com). Issues are welcome; see
[CONTRIBUTING](CONTRIBUTING.md).

To report a security problem, use **Report a vulnerability** in this repository's Security tab, not
email or a public issue.

## License

[Apache 2.0](LICENSE). Copies keep the [NOTICE](NOTICE) file.
