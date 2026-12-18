import StarHashKit
import SwiftUI
import UIKit

/// StarHash follows the system appearance in the owner's reference
/// neutrals, with the text colour as the accent: light mode is a white
/// page with #F5F6F5 for what is filled and #E1E1E1 round what is
/// outlined, words in #171717 and #707070; dark mode is a #101010 page with
/// #262626 fills and #333333 outlines, words in #FAFBFA and #A3A3A3. The
/// accent is the near black #171717 in light mode and the near white
/// #FAFBFA in dark: it fills (buttons, the chart, the mark, the avatar)
/// with the page's own colour as the words on it (18:1 either way), and accent
/// words are the text colour. Red is kept for what deletes and what
/// failed, yellow for what is pending.
///
/// The page and its cards share their text colours in either appearance,
/// so the `SurfaceColor` tokens resolve the same on both; they keep the
/// page and container split for any colour that ever needs it. Each colour
/// resolves per appearance, so nothing else needs to know which mode is on.
extension Color {
    // MARK: The palette

    // Light mode, from the reference.
    static let brandWhite = Color.white
    /// What is filled on white (a list of actions, a summary), and a step
    /// further for the controls on it.
    static let brandMist = Color(red: 245 / 255, green: 246 / 255, blue: 245 / 255)
    static let brandCloud = Color(red: 235 / 255, green: 236 / 255, blue: 235 / 255)
    /// The line round an outlined card, and between rows.
    static let brandHairline = Color(red: 225 / 255, green: 225 / 255, blue: 225 / 255)
    static let brandDivider = Color(red: 223 / 255, green: 223 / 255, blue: 224 / 255)
    /// Words: #171717, the quieter #707070 (5:1), placeholders #8A8A8A
    /// (3.4:1).
    static let brandInk = Color(red: 23 / 255, green: 23 / 255, blue: 23 / 255)
    static let brandGrey = Color(red: 112 / 255, green: 112 / 255, blue: 112 / 255)
    static let brandMuted = Color(red: 138 / 255, green: 138 / 255, blue: 138 / 255)

    // Dark mode, from the reference.
    /// The dark page, #101010: a step darker than light mode's words, after
    /// the owner's reference.
    static let brandNight = Color(red: 16 / 255, green: 16 / 255, blue: 16 / 255)
    /// What is filled on the dark page, and a step further for the controls
    /// on it, which is also the line round an outlined card.
    static let brandCoal = Color(red: 38 / 255, green: 38 / 255, blue: 38 / 255)
    static let brandSlate = Color(red: 51 / 255, green: 51 / 255, blue: 51 / 255)
    static let brandDividerDark = Color(red: 61 / 255, green: 61 / 255, blue: 63 / 255)
    /// Words: #FAFBFA, the quieter #A3A3A3 (7.5:1), placeholders #808080
    /// (4.8:1).
    static let brandPaper = Color(red: 250 / 255, green: 251 / 255, blue: 250 / 255)
    static let brandPaperQuiet = Color(red: 163 / 255, green: 163 / 255, blue: 163 / 255)
    static let brandPaperMuted = Color(red: 128 / 255, green: 128 / 255, blue: 128 / 255)

    /// A payment still waiting for its SMS: yellow, #F2BB07, so the three
    /// states read apart at a glance: yellow pending, red failed, green
    /// confirmed.
    static let brandYellow = Color(red: 242 / 255, green: 187 / 255, blue: 7 / 255)

    /// Confirmed, the third status colour beside pending's yellow and
    /// failed's red: green, #64D27B, on the dark page (9:1), and a deeper
    /// #357444 on white (5.6:1), where the green itself is too light to read.
    /// StarHash's accent is black and white; this green only ever says
    /// something went through (a confirmed payment, a check that passed).
    static let brandGreen = Color(red: 100 / 255, green: 210 / 255, blue: 123 / 255)
    static let brandGreenDeep = Color(red: 53 / 255, green: 116 / 255, blue: 68 / 255)

    /// Blood red, #C1121F: delete buttons and failed payments (5.9:1 on
    /// white).
    static let brandRed = Color(red: 193 / 255, green: 18 / 255, blue: 31 / 255)

    /// The accent and brand colour as it fills: the near black on light
    /// mode's white, the near white on dark mode's #101010, the text
    /// colours themselves. What is drawn on it is the page's own colour
    /// (18:1 either way).
    static let brandFill = Color(light: .brandInk, dark: .brandPaper)
    static let brandOnFill = Color(light: .brandWhite, dark: .brandNight)

    // MARK: Pages

    /// Screen background: white, or #101010.
    static let starhashBackground = Color(light: .brandWhite, dark: .brandNight)
    /// Pay's background, the same as every page's.
    static let starhashPayBackground = Color.starhashBackground
    /// What is filled (a list of actions, the summary, fields): #F5F6F5 on
    /// white, #262626 on #101010.
    static let starhashCard = Color(light: .brandMist, dark: .brandCoal)
    /// A list row as a finger presses it, edge to edge: Activity's
    /// transactions, as a system list highlights a cell.
    static let starhashRowHighlight = Color(light: .brandMist, dark: .brandCoal)
    /// Controls sitting on a card (icon tiles, date pill, text fields).
    static let starhashCardRaised = Color(light: .brandCloud, dark: .brandSlate)
    /// The line round an outlined card (a transaction's details, Settings'
    /// groups).
    static let starhashOutline = Color(light: .brandHairline, dark: .brandSlate)
    /// Hairlines between rows.
    static let starhashSeparator = Color(light: .brandDivider, dark: .brandDividerDark)
    /// Hairlines between the rows of a settings list.
    static let starhashListSeparator = Color(light: .brandDivider, dark: .brandDividerDark)

    // MARK: Text

    /// #171717 on white and its fills (18:1, 17:1), #FAFBFA on #101010 and
    /// its fills (18:1, 15:1).
    static let starhashPrimaryText = SurfaceColor(light: .brandInk, dark: .brandPaper)
    /// The quieter text: 4.5:1 or more on either page and its fills.
    static let starhashSecondaryText = SurfaceColor(light: .brandGrey, dark: .brandPaperQuiet)
    /// Placeholders and muted marks, 3:1 or more on the page and on fills.
    static let starhashTertiaryText = SurfaceColor(light: .brandMuted, dark: .brandPaperMuted)
    /// Section titles and small print.
    static let starhashCaptionText = Color.starhashSecondaryText
    /// What failed and destructive actions as words: the blood red on
    /// white, a lighter red in dark mode, where the blood red is too dark to
    /// read.
    static let starhashDestructive = Color(
        light: .brandRed,
        dark: .init(red: 1, green: 123 / 255, blue: 123 / 255)
    )
    /// Buy's call buttons, the one glass left on Buy: Liquid Glass tinted
    /// the accent, with the phone in the page's colour on it.
    static let callGlassTint = Color.brandFill.opacity(0.92)
    static let callSolidFill = Color.clear
    static let callGlyph = Color.brandOnFill
    /// The period control's lens on the clear glass: a faint veil of the
    /// text colour, as the system's own selection reads.
    static let segmentedLens = Color(light: .black.opacity(0.07), dark: .white.opacity(0.14))
    static let segmentedLensEdge = Color(light: .black.opacity(0.08), dark: .white.opacity(0.18))
    /// A payment still waiting for its SMS: the yellow behind a pending
    /// badge, with near-black words on it (10:1), in either appearance.
    static let starhashUrgent = Color.brandYellow
    static let starhashOnUrgent = Color.brandInk
    /// Pending as words (on a transaction's page): the yellow itself in dark
    /// mode (11:1 on #101010), a deep amber on light mode's white (#8A6500,
    /// 5.3:1), where the yellow is 1.8:1.
    static let starhashUrgentText = Color(light: .init(red: 138 / 255, green: 101 / 255, blue: 0), dark: .brandYellow)
    /// Confirmed as words (on a transaction's page): the deep green on white,
    /// the green on #101010.
    static let starhashConfirmedText = Color(light: .brandGreenDeep, dark: .brandGreen)
    /// Confirmed as a fill (the verified tick, a ticked step), with the
    /// page's colour drawn on it.
    static let starhashConfirmed = Color(light: .brandGreenDeep, dark: .brandGreen)
    static let starhashOnConfirmed = Color(light: .white, dark: .brandNight)
    /// Money going out, as an arrow or an amount: the text colour. Red is
    /// kept for what failed or deletes.
    static let starhashOutgoing = SurfaceColor(light: .brandInk, dark: .brandPaper)
    /// A delete button's fill (Delete All Data, Delete Transaction): the
    /// blood red, in either appearance, with white words on it (6.2:1).
    static let starhashDestructiveButton = Color.brandRed
    static let starhashOnDestructive = Color.white
    /// Red as text straight on the page, the same as on a card.
    static let starhashDestructiveOnPage = Color.starhashDestructive
    /// Money coming in and a confirmed payment: the accent, the text
    /// colour. The arrow's direction tells it from money going out.
    static let starhashIncoming = SurfaceColor(light: .brandInk, dark: .brandPaper)
    /// Money received in Transactions' list: the confirmed green, deep on
    /// white and bright on #101010.
    static let starhashReceivedAmount = SurfaceColor(light: .brandGreenDeep, dark: .brandGreen)
    /// Drawn on `starhashIncoming` as a fill (the verified tick): the
    /// page's colour.
    static let starhashOnIncoming = SurfaceColor(light: .brandWhite, dark: .brandNight)

    // MARK: Text on Pay

    /// Pay's text, the same as every page's.
    static let payPrimaryText = Color(light: .brandInk, dark: .brandPaper)
    static let paySecondaryText = Color(light: .brandGrey, dark: .brandPaperQuiet)
    /// The amount's zero, a placeholder: 3:1, as large text needs.
    static let payPlaceholderText = Color(light: .brandMuted, dark: .brandPaperMuted)
    /// Pay's primary button: the accent with the page's colour on it, as
    /// every primary button.
    static let payButtonFill = Color.brandFill
    static let payButtonLabel = Color.brandOnFill
    /// Glass on Pay: clear, as on every page.
    static let payGlassTint = Color.clear
    /// The pressed digit's flash as it lifts: the quieter grey, since the
    /// accent is the digit's own colour.
    static let payKeypadFlash = Color(light: .brandGrey, dark: .brandPaperQuiet)
    /// Glass on any page: clear.
    static let starhashGlassTint = Color.clear
    /// The soft lift under glass that floats over a list (the recipient
    /// screen's Total), so it parts from the white page in light mode; dark
    /// mode's glass reads on its own.
    static let floatingShadow = Color(light: .black.opacity(0.1), dark: .clear)
    /// Pills and recipient tiles on Pay, and the primary button there
    /// when disabled: the fills' colour.
    static let payWash = Color(light: .brandMist, dark: .brandCoal)

    // MARK: The accent

    /// The accent as a fill: primary buttons, chart bars, a filled check.
    /// The near black on white, the near white on #101010.
    static let starhashInk = SurfaceColor(light: .brandInk, dark: .brandPaper)
    /// Text and glyphs drawn on `starhashInk`: the page's colour.
    static let starhashOnInk = SurfaceColor(light: .brandWhite, dark: .brandNight)
    /// The accent as text or a thin mark (a chosen check): the text colour.
    static let starhashAccentText = SurfaceColor(light: .brandInk, dark: .brandPaper)
    /// The accent as a graphic that has to stand out (a selection ring,
    /// progress).
    static let starhashAccentGraphic = SurfaceColor(light: .brandInk, dark: .brandPaper)
    /// A switched-on toggle: the near black in light mode; in dark, the
    /// muted grey, since the system's white knob would vanish on the near
    /// white (4:1 against the knob).
    static let starhashSwitchOn = Color(light: .brandInk, dark: .brandPaperMuted)
    /// The accent under a glyph the system always draws white: a swipe
    /// action other than a delete (Buy's Pin) and a map marker's balloon.
    /// The near black in light mode and the muted grey in dark, as a
    /// switch is, since the white glyph vanished on the near white.
    static let starhashSystemTint = Color(light: .brandInk, dark: .brandPaperMuted)

    /// The StarHash mark's star, drawn bare: the accent.
    static let starhashMarkGlyph = SurfaceColor(light: .brandInk, dark: .brandPaper)

    /// The accent as a surface you press or read as a block (buttons, the
    /// chart's bars, onboarding's symbols), lit from above the same way in
    /// either appearance: lighter at the top and deeper at the foot, by the
    /// same step in lightness on the near black (#333333 to #0A0A0A) and the
    /// near white, which can go no lighter (#FFFFFF to #D4D4D4). The words on
    /// it keep 12:1 or more from top to foot. Drawn with `AccentLitStyle`.
    static let accentLitTop = SurfaceColor(
        light: Color(red: 51 / 255, green: 51 / 255, blue: 51 / 255),
        dark: .white
    )
    static let accentLitFoot = SurfaceColor(
        light: Color(red: 10 / 255, green: 10 / 255, blue: 10 / 255),
        dark: Color(red: 212 / 255, green: 212 / 255, blue: 212 / 255)
    )

    /// Letters a search matched: the text colour on a wash of it, so the
    /// match reads apart from the rest of the name.
    static let pickerMatch = SurfaceColor(light: .brandInk, dark: .brandPaper)
    static let pickerMatchBackground = Color(light: .brandInk.opacity(0.1), dark: .brandPaper.opacity(0.18))

    /// Sheets: the solid surface cards sit on (the fills' colour), the
    /// quieter text, and the fill of a filled button that is not the accent.
    static let sheetSurface = Color(light: .brandMist, dark: .brandCoal)
    static let sheetSecondaryText = Color.starhashSecondaryText
    /// Small fills inside a sheet (icon circles, a monogram tile, a pill, a
    /// disabled button): a step past its cards, so they read on the sheet and
    /// on its cards alike.
    static let sheetChip = Color(light: .brandCloud, dark: .brandSlate)
    /// The glass of a sheet's header buttons (close, confirm, Edit): the
    /// sheet's chip grey in light mode, since white glass vanished into the
    /// white sheet and left a bare glyph; the usual clear glass in dark,
    /// which already reads on the dark sheet.
    static let sheetControlTint = Color(light: .brandCloud, dark: .clear)
    /// Text and marks straight on a sheet, with nothing behind them (a
    /// title, a hero name, a label, a text button): the sheet's own text
    /// colour.
    static let sheetBrandText = SurfaceColor(light: .brandInk, dark: .brandPaper)
    static let sheetFilledButton = Color(light: .brandInk, dark: .brandPaper)
    /// A disabled sheet button's label, on its `sheetChip` fill.
    static let sheetDisabledLabel = Color(light: .brandGrey, dark: .brandPaperQuiet)
    /// Verify's fill and words: the accent with the page's colour on it.
    static let confirmButton = Color.brandFill
    static let onConfirmButton = Color.brandOnFill
    /// The label on `sheetFilledButton`.
    static let sheetFilledLabel = Color(light: .white, dark: .brandNight)
    /// A sheet's background: the page's own white in light mode, the page's
    /// #101010 let mostly through the glass in dark.
    static let sheetGlassTint = Color(light: .brandWhite, dark: .brandNight.opacity(0.6))
    /// The tab bar's lens under the page showing: a veil of the text colour
    /// over the clear glass. Its rim is light along the top and dark down
    /// the sides, as glass's is.
    static let tabBarLens = Color(light: .black.opacity(0.07), dark: .brandPaper.opacity(0.16))
    static let tabBarLensEdgeLight = Color(light: .white.opacity(0.8), dark: .white.opacity(0.22))
    static let tabBarLensEdgeDark = Color(light: .black.opacity(0.1), dark: .black.opacity(0.3))
    /// The note sheets' background: the page's own colour, so the note
    /// reads as a page.
    static let noteSheetBackground = Color(light: .brandWhite, dark: .brandNight)
    /// The developer's note in the brand's own colours, so it stands apart
    /// from the page it opens over: the page turned over, the near black
    /// note in light mode and the near white one in dark, its quieter words
    /// a little fainter, and its button the other way round. The note's
    /// content takes the opposite appearance (`NoteSheetFrame`), so these
    /// resolve against that one; `noteBrandPresentation`, behind the sheet,
    /// against the app's.
    static let noteBrandBackground = Color(light: .brandPaper, dark: .brandNight)
    static let noteBrandText = Color(light: .brandInk, dark: .brandPaper)
    static let noteBrandSecondary = Color.noteBrandText.opacity(0.78)
    static let noteBrandButton = Color.noteBrandText
    static let noteBrandButtonLabel = Color.noteBrandBackground
    static let noteBrandPresentation = Color.brandFill
    /// The solid line between a card's rows.
    static let sheetDivider = Color(light: .brandDivider, dark: .brandDividerDark)

    /// A profile without a photo: the fills' colour behind a person in the
    /// muted text.
    static let profilePhotoFill = Color.starhashCard
    static let profilePhotoGlyph = Color.starhashTertiaryText

    /// The carriers' own colours: their logos, and the rings round the
    /// chosen logo on onboarding's carrier step. StarHash's buttons are the
    /// accent whichever carrier pays.
    static let starhashMTN = Color(red: 1, green: 203 / 255, blue: 5 / 255)
    static let starhashOnMTN = Color(white: 0.08)
    static let starhashAirtel = Color(red: 228 / 255, green: 0, blue: 0)
    static let starhashOnAirtel = Color.white

    /// The close (xmark) glyph: the quieter text and lighter in weight than
    /// the other header glyphs (back, add, confirm).
    static let starhashCloseGlyph = Color.starhashSecondaryText

    // MARK: Widgets

    /// The widgets sit on the Home Screen's wallpaper in the app's page
    /// colours.
    static let widgetCard = Color(light: .brandWhite, dark: .brandNight)
    /// Words on the widgets: the text colours.
    static let widgetText = Color(light: .brandInk, dark: .brandPaper)
    /// The quieter words on a widget (the pill's "Pay").
    static let widgetSecondaryText = Color(light: .brandGrey, dark: .brandPaperQuiet)
    /// The widgets' tiles, pills and circles: a step past the fills, as the
    /// reference's grey tiles stand on its card.
    static let widgetChip = Color(light: .brandCloud, dark: .brandSlate)
    /// The widgets' symbols: the accent.
    static let widgetAccent = Color.brandFill

    // MARK: Distortion Wave

    /// The Distortion Wave's light as a sheet confirms something: a vivid
    /// green, as the owner's reference has it, deep enough on white to
    /// read.
    static let waveConfirmed = Color(
        light: Color(red: 0.13, green: 0.68, blue: 0.24),
        dark: Color(red: 0.38, green: 0.94, blue: 0.30)
    )
    /// As a payment fails, or something is turned off: StarHash's red,
    /// lifted in dark mode to glow.
    static let waveFailed = Color(light: .brandRed, dark: Color(red: 1.0, green: 0.32, blue: 0.34))
    /// The tick or cross on that circle.
    static let waveGlyph = Color.white

    // MARK: People Nearby's sonar

    /// The radar's dots (`RadarSonar`): the text colour, a little quieter,
    /// as a screen's phosphor.
    static let radarSonar = Color(light: Color.brandInk.opacity(0.55), dark: Color.brandPaper.opacity(0.6))

    // MARK: Report

    /// The white of a category's icon on its colour.
    static let reportIconGlyph = Color.white
    /// A soft drop under each category icon, as the reference's.
    static let reportIconShadow = Color.black.opacity(0.12)
    /// The words on Payment Types' orbs: a deep ink on their pale glass,
    /// as the reference's, in either appearance.
    static let reportOrbText = Color(red: 34 / 255, green: 32 / 255, blue: 52 / 255)
    /// The orbit the chosen orb's companions ride on, and its specks.
    static let reportOrbit = Color(light: .black.opacity(0.12), dark: .white.opacity(0.16))
    /// The summary's saving, in the reference's green: the one green word
    /// on the Report, beside its button.
    static let reportSaving = Color.starhashConfirmedText

    /// Each payment type's orb, after the reference's "Your mix": pale
    /// glass lit from the top left, deepening to its colour. Shops violet,
    /// people blue, what was bought gold.
    static func reportType(_ type: SpendingReport.PaymentType) -> (light: Color, deep: Color) {
        let pair: (UInt32, UInt32) = switch type {
        case .merchants: (0xE4DCFF, 0x8B6CFF)
        case .people: (0xD8ECFF, 0x4D9BFF)
        case .purchases: (0xFFF1C4, 0xF2B33D)
        }
        return (rgb(pair.0), rgb(pair.1))
    }

    /// `scale` below 1 darkens it, for words in the colour on white.
    private static func rgb(_ hex: UInt32, scale: Double = 1) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255 * scale, green: Double((hex >> 8) & 0xFF) / 255 * scale, blue: Double(hex & 0xFF) / 255 * scale)
    }

    /// A category's name in its own colour, as the summary writes it: the
    /// deep colour darkened enough to read on white in light mode (4.5:1
    /// or near it, and well past 3:1 at the summary's size), the light one
    /// on #101010 in dark.
    static func reportCategoryText(_ category: TransactionCategory) -> Color {
        let pair = reportCategoryHex(category)
        return Color(light: rgb(pair.deep, scale: 0.72), dark: rgb(pair.light))
    }

    /// Each category's two colours on the Report, after the owner's
    /// reference (groceries green, food orange, rides yellow, stays violet,
    /// travel cyan): its icon's circle runs from the light one at the top
    /// to the deep one, and its slice of the ring is the deep one. The one
    /// place StarHash shows hues beyond yellow and red, so the categories
    /// tell apart at a glance; white icons sit on every deep colour.
    static func reportCategory(_ category: TransactionCategory) -> (light: Color, deep: Color) {
        let pair = reportCategoryHex(category)
        return (rgb(pair.light), rgb(pair.deep))
    }

    private static func reportCategoryHex(_ category: TransactionCategory) -> (light: UInt32, deep: UInt32) {
        switch category {
        case .airtime: (0xFFD86B, 0xF2A900)
        case .bundles: (0x6FE0F0, 0x12AFD3)
        case .electricity: (0xFFC46B, 0xF08A00)
        case .water: (0x7DB4FF, 0x2F6BFF)
        case .tv: (0x9B9BFF, 0x5B4BF0)
        case .restaurant: (0xFFA77E, 0xFF5E3A)
        case .groceries: (0x8BE77A, 0x22B82F)
        case .transport: (0xFFDA66, 0xF5B300)
        case .bills: (0xA9B4CF, 0x5E6E95)
        case .shopping: (0xFF9ACB, 0xEC4B97)
        case .health: (0xFF8C99, 0xE93B53)
        case .education: (0x6FE2C4, 0x0FA586)
        case .family: (0xC29BFF, 0x8350F5)
        case .gifts: (0xFF95DF, 0xCF3BAE)
        case .savings: (0x7CD9A0, 0x1F9D5A)
        case .ownAccounts: (0xC4C4C4, 0x8E8E8E)
        case .other: (0xC9C9C9, 0x8A8A8A)
        }
    }

    /// One colour per appearance, resolved by the system whenever the
    /// appearance changes.
    init(light: Color, dark: Color) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light)
        })
    }
}

/// What a view sits on: the page, or a container on it. Every text and
/// accent colour is the same on both, but containers still say which they
/// are, for any colour that comes to need the difference.
enum StarHashSurface {
    /// Straight on the page, or on glass over it.
    case page
    /// Inside a card, a sheet, the Total card or any other container.
    case container
}

extension EnvironmentValues {
    /// Set to `.container` by every container.
    @Entry var starhashSurface: StarHashSurface = .page
}

/// A colour that resolves against the appearance and what it sits on:
/// light mode's page, light mode's containers, and dark mode. Use it as any
/// shape style; where a plain `Color` is needed, `color(in:)` resolves it.
struct SurfaceColor: ShapeStyle, Hashable {
    let page: Color
    let container: Color
    let dark: Color

    init(page: Color, container: Color, dark: Color) {
        self.page = page
        self.container = container
        self.dark = dark
    }

    /// The same colour on the page and in a container.
    init(light: Color, dark: Color) {
        self.init(page: light, container: light, dark: dark)
    }

    func resolve(in environment: EnvironmentValues) -> Color {
        color(in: environment)
    }

    /// The colour for `environment`'s appearance and surface.
    func color(in environment: EnvironmentValues) -> Color {
        color(scheme: environment.colorScheme, surface: environment.starhashSurface)
    }

    /// The colour for an appearance and surface, for a view that reads just
    /// those two: one reading `@Environment(\.self)` runs again for any
    /// change to the environment above it.
    func color(scheme: ColorScheme, surface: StarHashSurface) -> Color {
        if scheme == .dark { return dark }
        return surface == .container ? container : page
    }

    /// The colour inside a container, for the places that are always one
    /// (a UIKit sheet, a widget).
    var inContainer: Color { Color(light: container, dark: dark) }

    /// The colour on the page, for UIKit pieces drawn over it (navigation
    /// bar titles).
    var onPage: Color { Color(light: page, dark: dark) }
}

/// The accent lit from above (`accentLitTop` to `accentLitFoot`), for the
/// appearance it is drawn in: every primary, sheet and capsule button, the
/// chart's bars and onboarding's symbols wear it, so they read as one kind
/// of thing in light and dark alike. Disabled buttons stay flat.
struct AccentLitStyle: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> LinearGradient {
        LinearGradient.starhashAccentLit(in: environment)
    }
}

extension ShapeStyle where Self == AccentLitStyle {
    static var starhashAccentLit: AccentLitStyle { AccentLitStyle() }
}

extension LinearGradient {
    /// `AccentLitStyle` resolved, where a gradient itself is needed (the
    /// chart's bars).
    static func starhashAccentLit(in environment: EnvironmentValues) -> LinearGradient {
        starhashAccentLit(scheme: environment.colorScheme, surface: environment.starhashSurface)
    }

    static func starhashAccentLit(scheme: ColorScheme, surface: StarHashSurface) -> LinearGradient {
        LinearGradient(
            colors: [Color.accentLitTop.color(scheme: scheme, surface: surface), Color.accentLitFoot.color(scheme: scheme, surface: surface)],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

extension SurfaceColor {
    // The tokens again, for implicit member syntax where a SurfaceColor is
    // expected.
    static var starhashPrimaryText: SurfaceColor { Color.starhashPrimaryText }
    static var starhashSecondaryText: SurfaceColor { Color.starhashSecondaryText }
    static var starhashTertiaryText: SurfaceColor { Color.starhashTertiaryText }
    static var starhashIncoming: SurfaceColor { Color.starhashIncoming }
    static var starhashOnIncoming: SurfaceColor { Color.starhashOnIncoming }
    static var starhashInk: SurfaceColor { Color.starhashInk }
    static var starhashOnInk: SurfaceColor { Color.starhashOnInk }
    static var starhashAccentText: SurfaceColor { Color.starhashAccentText }
    static var starhashMarkGlyph: SurfaceColor { Color.starhashMarkGlyph }
    static var pickerMatch: SurfaceColor { Color.pickerMatch }
    static var sheetBrandText: SurfaceColor { Color.sheetBrandText }
    static var starhashCaptionText: SurfaceColor { Color.starhashCaptionText }
    static var starhashAccentGraphic: SurfaceColor { Color.starhashAccentGraphic }
    static var sheetSecondaryText: SurfaceColor { Color.sheetSecondaryText }
    static var starhashCloseGlyph: SurfaceColor { Color.starhashCloseGlyph }
}

extension View {
    /// Marks this view as a container's content, so `SurfaceColor`s inside
    /// it take their container colours.
    func starhashContainerSurface() -> some View {
        environment(\.starhashSurface, .container)
    }
}

enum StarHashMetrics {
    static let screenPadding: CGFloat = 16
    static let cardRadius: CGFloat = 26
    /// Outlined cards and the action list under them, as the reference's.
    static let outlinedCardRadius: CGFloat = 24
    static let rowRadius: CGFloat = 24
    static let primaryButtonHeight: CGFloat = 58
    /// Every page's title, in the system bar or drawn by the page: 21pt
    /// bold, a size up and a weight up on the system bar's 17 semibold.
    static let pageTitleSize: CGFloat = 21
}

extension Font {
    // Text, titles and numbers are set in Space Grotesk, the app's typeface
    // (a variable font, weights 300 to 700). Use `starhash(_:weight:)` where a text style fits,
    // `starhashFont(_:weight:)` for an exact size and `starhashNumber` for
    // a number, never Font.system, so the size still follows Dynamic Type.
    // SF Symbols keep .system sizes.
    //
    // The weights follow GO Club's, measured from its screens: text is
    // medium (500) unless it says otherwise, buttons semibold, headings and
    // numbers bold, and large headings tighten (`StarHashTracking`).

    /// The typeface's family name, as registered from `UIAppFonts`.
    static let starhashFamily = "Space Grotesk"

    /// Space Grotesk at a text style's size, scaling with it: medium, and
    /// headline semibold, unless told otherwise.
    static func starhash(_ style: Font.TextStyle, weight: Font.Weight? = nil) -> Font {
        .custom(starhashFamily, size: style.starhashDefaultSize, relativeTo: style)
            .weight(weight ?? (style == .headline ? .semibold : .medium))
    }

    /// Space Grotesk at a size that never scales, for the onboarding
    /// pictures, which are drawn at one size like an image.
    static func starhashFixed(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .custom(starhashFamily, fixedSize: size).weight(weight)
    }

    /// Space Grotesk for numbers (amounts, the keypad, codes, phone
    /// numbers), with figures all of one width so a total does not shift as
    /// it changes: `size` at the default text size, scaling like the style
    /// nearest it.
    static func starhashNumber(_ size: CGFloat, weight: Font.Weight = .medium, relativeTo style: Font.TextStyle? = nil) -> Font {
        .custom(starhashFamily, size: size, relativeTo: style ?? .starhashNearest(to: size))
            .weight(weight)
            .monospacedDigit()
    }

    /// Big titles on a page (Auto-verify's steps): Title 1 bold, 28pt at
    /// the default text size. Pair it with `StarHashTracking.display(28)`.
    static let starhashTitle = Font.starhash(.title, weight: .bold)
}

/// How much large headings tighten, after GO Club's: not at all up to
/// 24pt, then more as they grow, to 2% of the size from 40pt. Numbers keep
/// their spacing, as GO Club's do; pass `tracking: 0` for them.
enum StarHashTracking {
    static func display(_ size: CGFloat) -> CGFloat {
        let amount = min(max((size - 24) / 16, 0), 1) * 0.02
        return -size * amount
    }

    /// Whether a weight is heavy enough to tighten.
    static func tightens(_ weight: Font.Weight) -> Bool {
        [.semibold, .bold, .heavy, .black].contains(weight)
    }
}

extension View {
    /// An exact design size that still follows Dynamic Type: `size` at the
    /// default text size, scaled like `style` at every other size. Use this
    /// instead of `.font(.system(size:))` for any text.
    /// `tracking` nil tightens a large semibold or bold heading as
    /// `StarHashTracking` says; numbers pass 0.
    func starhashFont(
        _ size: CGFloat,
        weight: Font.Weight = .medium,
        design: Font.Design = .default,
        relativeTo style: Font.TextStyle? = nil,
        tracking: CGFloat? = nil
    ) -> some View {
        modifier(ScaledSystemFont(size: size, weight: weight, design: design, style: style ?? .starhashNearest(to: size), tracking: tracking))
    }
}

private struct ScaledSystemFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight
    private let design: Font.Design
    private let tracking: CGFloat?

    init(size: CGFloat, weight: Font.Weight, design: Font.Design, style: Font.TextStyle, tracking: CGFloat?) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: style)
        self.weight = weight
        self.design = design
        self.tracking = tracking
    }

    func body(content: Content) -> some View {
        // Monospaced stays the system's, for codes typed digit by digit.
        if design == .monospaced {
            content.font(.system(size: size, weight: weight, design: design))
        } else {
            content
                .font(.custom(Font.starhashFamily, fixedSize: size).weight(weight))
                .tracking(tracking ?? (StarHashTracking.tightens(weight) ? StarHashTracking.display(size) : 0))
        }
    }
}

extension Font.TextStyle {
    /// The style's size at the default text size, as the system sets it.
    var starhashDefaultSize: CGFloat {
        switch self {
        case .largeTitle: 34
        case .title: 28
        case .title2: 22
        case .title3: 20
        case .headline, .body: 17
        case .callout: 16
        case .subheadline: 15
        case .footnote: 13
        case .caption: 12
        case .caption2: 11
        @unknown default: 17
        }
    }

    /// The text style whose default size is closest to `size`, so a custom
    /// size scales at the same rate as the text around it.
    static func starhashNearest(to size: CGFloat) -> Font.TextStyle {
        switch size {
        case ..<11.5: .caption2
        case ..<12.5: .caption
        case ..<14: .footnote
        case ..<15.5: .subheadline
        case ..<16.5: .callout
        case ..<18.5: .body
        case ..<21: .title3
        case ..<25: .title2
        case ..<31: .title
        default: .largeTitle
        }
    }
}

extension Image {
    /// A destructive menu item's icon, in the same red as its words. Menus
    /// draw an item's icon as a template in the text colour, so a red
    /// "Delete" sat beside a black bin; this one is coloured beforehand,
    /// in the system red the menu gives the words (light and dark alike),
    /// and kept as drawn.
    static func destructiveMenuIcon(_ symbol: String) -> Image {
        guard let image = UIImage.starhashSymbol(symbol) else { return Image(symbol: symbol) }
        return Image(uiImage: image.withTintColor(.systemRed, renderingMode: .alwaysOriginal))
    }
}

extension Text {
    /// Words decided at run time (a title handed to a shared component),
    /// looked up in the string catalog by their English, so they show in
    /// the app's language; shown as they are when the catalog has none.
    init(catalog text: String) {
        self.init(LocalizedStringKey(text))
    }
}

/// A destructive menu item with its icon red to match its words: "Delete"
/// in a long-press menu.
struct DestructiveMenuLabel: View {
    let title: String
    var symbol = "trash"

    init(_ title: String, symbol: String = "trash") {
        self.title = title
        self.symbol = symbol
    }

    var body: some View {
        Label {
            Text(catalog: title)
        } icon: {
            Image.destructiveMenuIcon(symbol)
        }
    }
}
