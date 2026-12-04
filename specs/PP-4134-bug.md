# PP-4134: [iOS] UI: Accessibility 200%: Fraud warning: Action buttons are too big; German title is cut on iPhone 16, iOS 26.5.2

Status: fixed (buttons); title deliberately not changed
Ticket: https://ginis.atlassian.net/browse/PP-4134

## Symptom

Two defects on the SwiftUI fraud warning screen (`FraudWarningView`) at
accessibility Dynamic Type sizes (QA: "200%", iPhone 16 / iOS 26.5.2,
iPad Air 5 / iOS 18.7.8, iPhone 11 Pro / iOS 27.0.1):

1. **Action buttons** ("Überweisung abbrechen" / "Trotzdem fortfahren"):
   the label text runs edge-to-edge inside the filled/outlined button with
   no inner margin, the umlaut of "Ü" is clipped at the top edge once the
   label wraps, and in landscape (buttons side by side) the two buttons end
   up with different heights because one label wraps and the other does not.
   Expected: text keeps an inner margin, nothing is clipped, the pair shares
   one height.
2. **German title** of the "Different IBANs" (`.qrPrinted`) and
   "Different IBANs and different countries" (`.combined`) variants is "cut":
   the single word "Unterschiedliche" is rendered as `Unterschiedlich` /
   `e IBANs …` — a hard mid-word break with no hyphen. Expected: the title
   wraps legibly. The country-only variant ("IBAN passt nicht zum Land des
   Absenders") has no long word and is not affected.

## Reproduction

No fraud document or network needed. Host `FraudWarningView` in a
`UIHostingController` inside a 393×852 window (iPhone 16), run the test
bundle with `-testLanguage de -testRegion DE`, and override
`GiniBankConfiguration.shared.textStyleFonts` with
`UIFontMetrics(forTextStyle:).scaledFont(for:compatibleWith:)` using a
`UITraitCollection(preferredContentSizeCategory:)` of
`.accessibilityLarge` (AX2) … `.accessibilityExtraExtraExtraLarge` (AX5).
(Setting only the SwiftUI `dynamicTypeSize` environment is *not* a faithful
repro: the fraud screen fonts come from `textStyleFonts`, which are
`UIFontMetrics`-scaled `UIFont`s bridged via `Font(giniFont:)`, so they
follow the UIKit content-size category, not the SwiftUI environment.)

Rendering `hosting.view.layer` to a PNG shows:

| Size | Title (de, `.qrPrinted`) | Buttons (portrait) |
|------|--------------------------|--------------------|
| AX2 (title2 37pt, body 31pt) | wraps at word boundaries | text flush to left/right edge of the blue button |
| AX3 (41pt / 37pt) | wraps at word boundaries (word 313pt < 345pt available) | cancel wraps to 2 lines, "Ü" diaeresis touches/clips the button top; landscape pair: 2-line vs 1-line, unequal height |
| AX4 (46pt / 43pt) | `Unterschiedlich` / `e IBANs in` (word 351pt > 345pt) | as above |
| AX5 (52pt / 48pt) | `Unterschiedlic` / `he IBANs in` (word 395pt) | as above |

Available title width = 393 − 2 × `Constants.outerPadding` (24) = 345pt.
Whether QA's "200%" lands at AX3 or AX4 on iOS 26.5.2 is not pinned down
(see Open questions), but the mechanism is the same: the word is wider than
the column.

## Root cause

### Buttons — `BankSDK/GiniBankSDK/Sources/GiniBankSDK/Core/FraudDetection/FraudMismatch/FraudWarningView.swift`

`cancelButton` (lines 309–316) and `proceedButton` (lines 318–325) build the
label as

```swift
Text(viewModel.cancelCTA)
    .font(Font(giniFont: FraudWarningFonts.font(.bodyBold)))
    .frame(maxWidth: .infinity, minHeight: Constants.buttonMinHeight)
```

and `GiniButtonStyle.makeBody` (GiniUtilites, `GiniButtonConfiguration.swift`
lines 117–131) paints the background/border exactly on `configuration.label`'s
bounds. There is no inner padding anywhere in the chain, so:

- horizontally the text may occupy the full button width → "text too close
  to the edge";
- vertically the label height is exactly the text's line box; once the text
  is taller than `buttonMinHeight` (50) nothing separates glyph ascenders
  (the "Ü" diaeresis) from the shape's top edge → clipped umlaut;
- there is no `multilineTextAlignment(.center)` / `fixedSize(vertical:)` on
  the label, so wrapping is not explicitly centred/guaranteed (the sibling
  `IBANSelectionSheet` continue button already sets `fixedSize`).

`buttonStack` (lines 283–293) places the two buttons in an `HStackLayout`
when `buttonsUseHorizontalAxis` is true. `HStack` does not equalise child
heights; each button takes its own label height, so a 2-line Cancel next to
a 1-line Proceed yields the "disproportionate" pair.

### Title — same file, `titleAndSubtitle` (lines 95–101) + German strings

`Text(viewModel.title)` is a plain SwiftUI `Text` inside a `ScrollView`
with unlimited height. When a single word is wider than the proposed width,
SwiftUI/TextKit falls back to character wrapping (no hyphen, no scaling):
that is the "cut" title. Two German titles start with the 16-letter word
"Unterschiedliche":

- `ginibank.fraud.warning.title.qr.printed` (de.lproj/Localizable.strings:170)
- `ginibank.fraud.warning.title.combined` (de.lproj/Localizable.strings:181)

At title2-bold ≥ 46pt (AX4 in the probe; earlier on any narrower column)
the word exceeds 345pt.

Verified in the probe:

- `.minimumScaleFactor(0.7)` on the title does **nothing** here — inside a
  `ScrollView` the text is never height-constrained, so SwiftUI prefers
  character wrapping over scaling.
- A soft hyphen (U+00AD) anywhere in the string switches TextKit to
  dictionary hyphenation for that paragraph: the word then renders as
  `Unterschiedli-` / `che IBANs …` (valid German syllable break) at AX4 and
  AX5, with no character-level cut.

## Proposed fix

Decision (2026-12-04): only the button fix ships. Hyphenating the title —
whether via soft hyphens in the German strings or via a code-side helper —
was rejected; the strings stay as they are and the title keeps the system's
default wrapping at the largest accessibility sizes.

Minimal, one file, no public API change.

1. `FraudWarningView.swift`
   - Label of both CTAs:
     `Text(...)` → add `.multilineTextAlignment(.center)`,
     `.fixedSize(horizontal: false, vertical: true)`,
     `.padding(.horizontal, Constants.buttonHorizontalPadding)` (16),
     `.padding(.vertical, Constants.buttonVerticalPadding)` (8), then
     `.frame(maxWidth: .infinity, minHeight: Constants.buttonMinHeight, maxHeight: .infinity)`.
     Default sizes are unchanged: 22pt line + 16pt padding = 38pt < 50pt
     min height.
   - `buttonStack`: `.fixedSize(horizontal: false, vertical: true)` on the
     layout so the `HStack` row takes the tallest label's ideal height and
     both labels (now `maxHeight: .infinity`) fill it → equal heights in
     landscape/iPad. In the portrait `VStack` the modifier is a no-op.
   - New `Constants` entries for the two paddings (no magic numbers).
2. Title: no change (see decision above). Options verified in the probe and
   available if revisited: soft hyphen in the German strings (works,
   TextKit then hyphenates "Unterschiedli-che"); a code-side helper that
   inserts soft hyphens via `CFStringGetHyphenationLocationBeforeIndex`;
   a `UILabel` bridge with `adjustsFontSizeToFitWidth` (shrinks instead);
   or shorter German copy. `minimumScaleFactor` on the SwiftUI `Text` does
   not help inside the `ScrollView`.

Not touched: `GiniButtonStyle` (shared, would change every SwiftUI button),
`IBANSelectionSheet`'s continue button (same padding gap but not reported —
see Out of scope).

## Regression test plan

Location: `BankSDK/GiniBankSDK/Tests/GiniBankSDKTests/FraudMismatch/`,
Swift Testing (`@Suite`/`@Test`/`#expect`) matching
`FraudWarningViewRenderingTests.swift`.

1. Title: no regression test, since the title is intentionally unchanged.
2. **Button label keeps an inner margin and is not clipped**
   (`FraudWarningButtonInsetsTests`): host `FraudWarningView` at AX3 fonts in
   a 393×852 window, render `hosting.view.layer` to a bitmap, locate the
   primary button by its `primaryButtonConfiguration.backgroundColor` rows,
   and assert that (a) the 12pt-wide strips inside the left and right edges
   and (b) the 4pt strip under the top edge contain only background pixels.
   Fails today (white glyph pixels in the left strip at AX2/AX3 and in the
   top strip at AX3); passes after.
3. **Side-by-side buttons share a height**: same bitmap technique with
   `verticalSizeClass == .compact` on an 852-wide canvas; assert the blue
   button's row span equals the outlined button's border-colour row span.
   Fails today at AX3 (2-line vs 1-line); passes after.

Then run `make lint scheme=GiniBankSDK` and the `GiniBankSDKTests` scheme
on iPhone 16 / iOS 26.2 (`-testLanguage de`).

Implemented as `FraudWarningAccessibilitySizeTests.swift` (nested in
`GiniConfigurationSharedStateSuite`). The German table is forced through
`customResourceBundle`, so the suite is independent of the runner language.
Verified: both button tests fail on the pre-fix sources (label: text in the
12pt edge strips at AX2, glyphs in the top 4pt at AX3; landscape: 88pt vs
50pt) and pass after the fix. Full
`GiniBankSDKTests` scheme: 216 tests green. `make lint` could not run
locally (bundler/ruby 2.7.3 gem error); the equivalent
`xcodebuild build -scheme GiniBankSDK` on iPhone 15 Pro / iOS 17.2 succeeded.

## Out of scope

- German title character-wrap at AX4+ ("Unterschiedliche"): diagnosed
  above, fix rejected for this ticket. Needs a product/copy decision; tell
  QA the title part of PP-4134 is not addressed by this change.

- `IBANSelectionSheet` continue button has the same zero-inset label; not
  reported by QA. Could be aligned in a follow-up (same padding constants).
- Ticket comment of 2026-12-04 attaches "Already paid" / "Credit note" sheets
  at 200%. Those are CaptureSDK UIKit screens
  (`InfoBottomSheetViewController` via `CreditNoteWarningViewController` /
  `DocumentMarkedAsPaidViewController`), a different module and code path.
  Needs its own ticket if the screenshots show a defect.
- `textStyleFonts` are scaled once at `GiniBankConfiguration` init; changing
  the system text size while the app runs does not re-scale the fraud screen
  fonts. Pre-existing, not part of this ticket.
- Host apps overriding the German title via their own bundle will not get
  the soft hyphen (3-level lookup). Documented behaviour of string overrides.

## Open questions

- Exact Dynamic Type bucket behind QA's "200%" on iOS 26.5.2 (probe needed
  AX4 for the cut on a 393pt-wide column; iOS 26 sheet insets or a bigger
  bucket would move the threshold down). Does not change the fix.
- Figma (39413-28112) could not be fetched in this session (Figma MCP
  unavailable); 16pt horizontal / 8pt vertical label inset chosen to match
  the Material button defaults the Android warning sheet uses. Adjust if the
  design specifies different values.
