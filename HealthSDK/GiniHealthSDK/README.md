<p align="center">
<img src="./GiniHealth_Logo.png" width="250">
</p>

# Gini Health SDK for iOS

[![Platform](https://img.shields.io/badge/platform-iOS-lightgrey.svg)]()
[![Devices](https://img.shields.io/badge/devices-iPhone%20%7C%20iPad-blue.svg)]()
[![Swift version](https://img.shields.io/badge/swift-5.0-orange.svg)]()
[![Swift package manager](https://img.shields.io/badge/Swift_Package_Manager-compatible-orange?style=flat-square)]()

The Gini Health SDK provides components for uploading, reviewing and analyzing photos of invoices and remittance slips.

By integrating this SDK into your application you can allow your users to easily upload a picture of a document, review it and get analysis results from the Gini backend, create a payment and send it to the prefferable payment provider.

## Documentation

Further documentation with installation, integration or customization guides can be found in our [website](https://developer.gini.net/gini-mobile-ios/GiniHealthSDK/index.html).

## Example apps

We are providing example app for Swift. This app demonstrates how to integrate the Gini Health SDK with the [Gini Capture SDK](https://gini.atlassian.net/wiki/spaces/ICSV/overview).

An example banking app is available in the [Gini Mobile iOS Monorepo](https://github.com/gini/gini-mobile-ios/tree/main/BankSDK/GiniBankSDKExample) repository.
To check the redirection to the Banking app please run Bank example before the Health example. You can use the same Gini Health API client credentials in the example banking app as in your app, if not otherwise specified.
To inject your API credentials into the Health and Bank example apps, copy [`HealthSDK/GiniHealthSDKExample/.env.example`](https://github.com/gini/gini-mobile-ios/blob/main/HealthSDK/GiniHealthSDKExample/.env.example) and [`BankSDK/GiniBankSDKExample/.env.example`](https://github.com/gini/gini-mobile-ios/blob/main/BankSDK/GiniBankSDKExample/.env.example) each to `.env.local` in the same folder and fill in your values. The build phase on each example target reads `.env.local` and generates `Credentials.swift` on every build. `.env.local` is gitignored; activate the pre-commit hook once per clone with `git config core.hooksPath .githooks` to keep secrets out of commits. `FIREBASE_API_KEY` is optional — only our internal example-app Firebase integration (Analytics / Crashlytics) uses it; integrators without a Firebase project of their own can leave it blank.

## Requirements

- iOS 17+
- Xcode 26+

**Note:**
In order to have better analysis results it is highly recommended to enable only devices with 8MP camera and flash. These devices would be:

* iPhones with iOS 17 or higher.
* iPad Pro devices (iPad Air 2 and iPad Mini 4 have 8MP camera but no flash).

## Author

Gini GmbH, hello@gini.net

## License

The Gini Health SDK for iOS is licensed under a Private License. See [the license](https://developer.gini.net/gini-mobile-ios/GiniHealthSDK/license.html) for more info.

**Important:** Always make sure to ship all license notices and permissions with your application.
