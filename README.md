# I2TOCR for iOS

Scan a photo or import an image, extract the text, and revisit earlier scans. The app is built with SwiftUI and SwiftData. This repository contains the iOS source. You can also [try the free web version](https://bardouei.space/i2t/).

## Choose a recognition engine

- **Vision AI** runs text recognition on the device using Apple Vision. Use this mode when you want the image to stay on your device.
- **Cloud OCR** uploads an image to the configured OCR service for Persian and English recognition. Use a non-sensitive sample when testing. Network access is required for this mode.

The [recognition service](i2tocr/Data/Remote/OCRService.swift) selects the engine. The [cloud request builder](i2tocr/Data/Remote/OCRNetworkModels.swift) prepares the upload, and the [SwiftData repository](i2tocr/Data/Repositories/OCRRepository.swift) manages local history.

## Run the app

1. Open `i2tocr.xcodeproj` in Xcode with an iOS 26 or newer simulator runtime. The project was tested with Xcode 27.2.
2. Select the `i2tocr` scheme and an iPhone simulator. For camera capture, use a physical device with your own signing team.
3. Run the app, complete onboarding, and choose **New scan**. Import an image containing printed text to try the local engine.

## Run the focused test suite

Use an installed simulator name from `xcrun simctl list devices available`. The command below runs the four non-UI test classes. It covers local recognition, image preparation, response handling, scan persistence, and view model behavior.

```sh
xcodebuild test -project i2tocr.xcodeproj -scheme i2tocr \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -parallel-testing-enabled NO \
  -only-testing:i2tocrTests/OCRUseCaseTests \
  -only-testing:i2tocrTests/OCRRepositoryTests \
  -only-testing:i2tocrTests/HomeViewModelTests \
  -only-testing:i2tocrTests/i2tocrTests
```

For UI scenarios, see [the test plan](TestPlan.xctestplan). The focused suite does not verify the live cloud service.

## Related repositories

[Web client](https://github.com/i2tOCR/i2tocr-Web) · [OCR service](https://github.com/i2tOCR/i2tocr-OCR)
