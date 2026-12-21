# Not Now

An open-source iOS app that helps you pause impulse purchases before they become spending.

Save the thing you want, let the urge cool off for a day, a week or a month, then decide with a clear head. Not Now keeps track of what you nearly bought and how much you saved by skipping it.

[Download on the App Store](https://apps.apple.com/app/id6785241329)

![Not Now screenshots](app-store/screenshots/iphone-6.9/01-pause-before-you-buy.png)

## Features

- Save a purchase idea in seconds. Paste a product link and the name and price fill in.
- Choose a cooldown: 24 hours, 5, 7, 14 or 30 days.
- Get a local reminder when an item is ready for a decision.
- Mark it bought or not bought, and see the money you did not spend.
- Track prices in EUR, GBP or USD, with totals converted to your main currency.

## Privacy

No account, no ads, no analytics, no backend. Your purchase log stays on your device. See [PRIVACY.md](PRIVACY.md).

## Build

Requirements: Xcode 26 and [XcodeGen](https://github.com/yonaskolb/XcodeGen). The app targets iOS 17.

```sh
xcodegen generate
open NotYet.xcodeproj
```

Run the tests:

```sh
xcodebuild test -project NotYet.xcodeproj -scheme NotYet \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

## Contributing

Bug reports and ideas are welcome in [issues](https://github.com/lucasscariot/not-now/issues). Commits follow Conventional Commits; see [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE)
