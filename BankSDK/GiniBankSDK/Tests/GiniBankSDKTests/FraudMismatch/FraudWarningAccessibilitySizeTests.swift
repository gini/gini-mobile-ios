//
//  FraudWarningAccessibilitySizeTests.swift
//  GiniBankSDKTests
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import SwiftUI
import UIKit
import Testing
import GiniUtilites
@testable import GiniBankSDK

/**
 Regression coverage for PP-4134: the fraud warning CTAs at accessibility
 Dynamic Type sizes. The screen's fonts come from
 `GiniBankConfiguration.shared.textStyleFonts`, which are `UIFontMetrics`
 scaled `UIFont`s, so the tests scale those directly with a
 `UITraitCollection(preferredContentSizeCategory:)` instead of relying on
 the SwiftUI `dynamicTypeSize` environment (which those fonts ignore).

 German strings are forced through `customResourceBundle` so the assertions
 do not depend on the test runner's language.
 */
extension GiniConfigurationSharedStateSuite {

    @Suite("FraudWarningView at accessibility sizes")
    @MainActor
    struct FraudWarningAccessibilitySizeTests {

        private static let qrIBAN = "PL12 1000 0111 0100 1000"
        private static let printedIBAN = "DE89 3704 0044 0532 0130 00"
        private static let content: FraudWarningContent = .qrPrinted(qrIBAN: qrIBAN,
                                                                     printedIBANs: [printedIBAN])

        /** iPhone 16 logical size. */
        private static let portraitSize = CGSize(width: 393, height: 852)
        /** Landscape width with a tall canvas so the scrolling button row is on screen. */
        private static let landscapeSize = CGSize(width: 852, height: 1800)

        // MARK: - Buttons

        @Test("Primary CTA label keeps an inner margin and is not clipped at the top",
              arguments: [UIContentSizeCategory.accessibilityLarge, .accessibilityExtraLarge])
        func primaryLabelKeepsInnerMargin(category: UIContentSizeCategory) throws {
            let harness = Harness(category: category)
            defer { harness.restore() }

            let bitmap = try harness.render(content: Self.content,
                                            size: Self.portraitSize,
                                            verticalSizeClass: .regular)
            let accent = Harness.rgb(GiniBankConfiguration.shared.primaryButtonConfiguration.backgroundColor)
            let columns = Int(Harness.outerPadding)..<Int(Self.portraitSize.width - Harness.outerPadding)
            let button = try #require(bitmap.rowSpan(of: accent, columns: columns),
                                      "primary button not found in the render")

            let corner = Harness.cornerExclusion
            let leftStrip = (columns.lowerBound + 2)..<(columns.lowerBound + 2 + Harness.minimumInset)
            let rightStrip = (columns.upperBound - 2 - Harness.minimumInset)..<(columns.upperBound - 2)
            let innerRows = (button.lowerBound + corner)...(button.upperBound - corner)
            let leftClear = bitmap.allPixels(in: leftStrip, rows: innerRows, match: accent)
            let rightClear = bitmap.allPixels(in: rightStrip, rows: innerRows, match: accent)
            #expect(leftClear, "label text reaches into the left \(Harness.minimumInset)pt of the primary button")
            #expect(rightClear, "label text reaches into the right \(Harness.minimumInset)pt of the primary button")

            let topRows = (button.lowerBound + 1)...(button.lowerBound + Harness.minimumTopInset)
            let innerColumns = (columns.lowerBound + corner)..<(columns.upperBound - corner)
            let topClear = bitmap.allPixels(in: innerColumns, rows: topRows, match: accent)
            #expect(topClear, "label glyphs touch the top edge of the primary button")
        }

        @Test("Side-by-side CTAs share one height when only one label wraps")
        func sideBySideButtonsShareHeight() throws {
            let harness = Harness(category: .accessibilityExtraLarge)
            defer { harness.restore() }
            harness.useFilledSecondaryButton()

            let bitmap = try harness.render(content: Self.content,
                                            size: Self.landscapeSize,
                                            verticalSizeClass: .compact)
            let accent = Harness.rgb(GiniBankConfiguration.shared.primaryButtonConfiguration.backgroundColor)
            let secondary = Harness.rgb(GiniBankConfiguration.shared.secondaryButtonConfiguration.backgroundColor)
            let midpoint = Int(Self.landscapeSize.width / 2)
            let leftColumns = Int(Harness.outerPadding)..<midpoint
            let rightColumns = midpoint..<Int(Self.landscapeSize.width - Harness.outerPadding)

            let primary = try #require(bitmap.rowSpan(of: accent, columns: leftColumns),
                                       "primary button not found in the render")
            let proceed = try #require(bitmap.rowSpan(of: secondary, columns: rightColumns),
                                       "secondary button not found in the render")

            #expect(abs(primary.count - proceed.count) <= 1,
                    "primary is \(primary.count)pt tall, secondary is \(proceed.count)pt tall")
        }
    }
}

// MARK: - Harness

/**
 Scales `GiniBankConfiguration.shared.textStyleFonts` to a content size
 category, forces the German string table, renders `FraudWarningView` to a
 1x bitmap, and restores the shared configuration afterwards.
 */
@MainActor
private final class Harness {

    static let outerPadding: CGFloat = 24
    /** Inner label margin the fix guarantees; the probe measures 12pt of it. */
    static let minimumInset = 12
    /** Rows under the button's top edge that must stay free of glyphs. */
    static let minimumTopInset = 4
    /** Rows/columns skipped at each end so the 14pt corner radius is never sampled. */
    static let cornerExclusion = 16

    private let savedFonts: [UIFont.TextStyle: UIFont]
    private let savedBundle: Bundle?
    private let savedSecondary: GiniButtonConfiguration
    private let configuration = GiniBankConfiguration.shared
    private var window: UIWindow?

    init(category: UIContentSizeCategory) {
        savedFonts = configuration.textStyleFonts
        savedBundle = configuration.customResourceBundle
        savedSecondary = configuration.secondaryButtonConfiguration

        configuration.customResourceBundle = Self.germanBundle
        for (style, base) in Self.baseFonts {
            configuration.textStyleFonts[style.scaled] = Self.scaledFont(style.metric,
                                                                         base: base,
                                                                         category: category)
        }
    }

    /** Restores the shared configuration and tears down the key window `render` created. */
    func restore() {
        configuration.textStyleFonts = savedFonts
        configuration.customResourceBundle = savedBundle
        configuration.secondaryButtonConfiguration = savedSecondary
        window?.isHidden = true
        window?.rootViewController = nil
        window = nil
    }

    /**
     The secondary configuration is blur-backed (transparent in light mode),
     which leaves nothing to measure. Swap in an opaque fill so the row-span
     scan can find the button.
     */
    func useFilledSecondaryButton() {
        configuration.secondaryButtonConfiguration = GiniButtonConfiguration(backgroundColor: .systemGreen,
                                                                             borderColor: .clear,
                                                                             titleColor: .black,
                                                                             shadowColor: .clear,
                                                                             cornerRadius: 14,
                                                                             borderWidth: 0,
                                                                             shadowRadius: 0,
                                                                             withBlurEffect: false)
    }

    func render(content: FraudWarningContent,
                size: CGSize,
                verticalSizeClass: UserInterfaceSizeClass) throws -> Bitmap {
        let viewModel = FraudWarningViewModel(content: content, eventHandler: nil)
        let root = FraudWarningView(viewModel: viewModel, onCancel: {}, onProceed: {})
            .environment(\.verticalSizeClass, verticalSizeClass)
            .environment(\.horizontalSizeClass, .compact)
        let hosting = UIHostingController(rootView: root)
        hosting.overrideUserInterfaceStyle = .light
        hosting.view.backgroundColor = .white

        let window = UIWindow(frame: CGRect(origin: .zero, size: size))
        window.overrideUserInterfaceStyle = .light
        window.rootViewController = hosting
        window.makeKeyAndVisible()
        self.window = window
        hosting.view.frame = window.bounds
        hosting.view.layoutIfNeeded()

        /// SwiftUI commits its layout on a later run-loop turn. Poll until the
        /// primary button's fill shows up in the render instead of sleeping a
        /// fixed interval, bounded so a broken layout fails fast with a message.
        let accent = Self.rgb(configuration.primaryButtonConfiguration.backgroundColor)
        let columns = Int(Self.outerPadding)..<Int(size.width / 2)
        let deadline = Date().addingTimeInterval(Self.layoutDeadline)
        while true {
            RunLoop.main.run(until: Date().addingTimeInterval(Self.layoutPollInterval))
            let bitmap = try Bitmap(image: Self.snapshot(hosting.view))
            if bitmap.rowSpan(of: accent, columns: columns) != nil {
                return bitmap
            }
            try #require(Date() < deadline,
                         "FraudWarningView did not render its primary button within \(Self.layoutDeadline)s")
        }
    }

    private static let layoutDeadline: TimeInterval = 2
    private static let layoutPollInterval: TimeInterval = 0.05

    private static func snapshot(_ view: UIView) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(bounds: view.bounds, format: format).image { context in
            view.layer.render(in: context.cgContext)
        }
    }

    // MARK: Fonts

    private struct Style {
        let scaled: UIFont.TextStyle
        let metric: UIFont.TextStyle
    }

    /** Mirrors the defaults in `GiniBankConfiguration.textStyleFonts` for the styles the fraud screen uses. */
    private static let baseFonts: [(Style, UIFont)] = [
        (Style(scaled: .title2Bold, metric: .title2), .boldSystemFont(ofSize: 22)),
        (Style(scaled: .headline, metric: .headline), .systemFont(ofSize: 17)),
        (Style(scaled: .subheadline, metric: .subheadline), .systemFont(ofSize: 15)),
        (Style(scaled: .body, metric: .body), .systemFont(ofSize: 17)),
        (Style(scaled: .bodyBold, metric: .body), .boldSystemFont(ofSize: 17)),
        (Style(scaled: .callout, metric: .callout), .systemFont(ofSize: 16)),
        (Style(scaled: .footnote, metric: .footnote), .systemFont(ofSize: 13)),
        (Style(scaled: .caption1, metric: .caption1), .systemFont(ofSize: 12)),
        (Style(scaled: .caption2, metric: .caption2), .systemFont(ofSize: 11))
    ]

    static func scaledFont(_ metric: UIFont.TextStyle,
                           base: UIFont,
                           category: UIContentSizeCategory) -> UIFont {
        UIFontMetrics(forTextStyle: metric)
            .scaledFont(for: base,
                        compatibleWith: UITraitCollection(preferredContentSizeCategory: category))
    }

    // MARK: Strings

    private static var germanBundle: Bundle? {
        giniBankBundle().url(forResource: "de", withExtension: "lproj").flatMap(Bundle.init(url:))
    }

    // MARK: Colors

    typealias RGB = (red: Int, green: Int, blue: Int)

    /** Expected colour converted into the bitmap's sRGB space so asset-catalog (P3) colours compare like-for-like. */
    static func rgb(_ color: UIColor) -> RGB {
        let resolved = color.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)).cgColor
        let converted = resolved.converted(to: Bitmap.colorSpace, intent: .defaultIntent, options: nil) ?? resolved
        let components = converted.components ?? []
        guard components.count >= 3 else { return (0, 0, 0) }
        return (Int(components[0] * 255), Int(components[1] * 255), Int(components[2] * 255))
    }
}

/**
 1x RGBA pixel buffer with the two queries the suite needs. Keeps its
 `description` short so a failed `#require` never dumps the pixel bytes.
 */
private struct Bitmap: CustomStringConvertible {

    var description: String { "Bitmap(\(width)×\(height))" }

    private let width: Int
    private let height: Int
    private let bytes: [UInt8]
    private static let tolerance = 12
    static let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

    init(image: UIImage) throws {
        let cgImage = try #require(image.cgImage)
        width = cgImage.width
        height = cgImage.height
        var buffer = [UInt8](repeating: 0, count: width * height * 4)
        let context = try #require(CGContext(data: &buffer,
                                             width: width,
                                             height: height,
                                             bitsPerComponent: 8,
                                             bytesPerRow: width * 4,
                                             space: Self.colorSpace,
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        bytes = buffer
    }

    private func matches(x: Int, y: Int, _ color: Harness.RGB) -> Bool {
        let offset = (y * width + x) * 4
        return abs(Int(bytes[offset]) - color.red) <= Self.tolerance
            && abs(Int(bytes[offset + 1]) - color.green) <= Self.tolerance
            && abs(Int(bytes[offset + 2]) - color.blue) <= Self.tolerance
    }

    /**
     Vertical span of the last filled button in `columns`: the final
     contiguous run of rows in which at least 10% of the columns carry
     `color`. Label glyphs never cover 90% of a row, so wrapped text keeps
     the run intact, while the accent-tinted shield icon higher up the
     screen (a few pixels per row) stays below the threshold.
     */
    func rowSpan(of color: Harness.RGB, columns: Range<Int>) -> ClosedRange<Int>? {
        let threshold = max(1, columns.count / 10)
        var span: ClosedRange<Int>?
        var runStart: Int?
        for y in 0..<height {
            let count = columns.reduce(0) { $0 + (matches(x: $1, y: y, color) ? 1 : 0) }
            if count >= threshold {
                runStart = runStart ?? y
                span = (runStart ?? y)...y
            } else {
                runStart = nil
            }
        }
        return span
    }

    func allPixels(in columns: Range<Int>,
                   rows: ClosedRange<Int>,
                   match color: Harness.RGB) -> Bool {
        rows.allSatisfy { y in columns.allSatisfy { x in matches(x: x, y: y, color) } }
    }
}
