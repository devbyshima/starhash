import StarHashKit
import SwiftUI

@main
struct StarHashApp: App {
    @Environment(\.scenePhase) private var scenePhase
    /// For the icon's quick actions (`QuickActions`).
    @UIApplicationDelegateAdaptor(StarHashAppDelegate.self) private var appDelegate

    private let store = AppEnvironment.store
    private let router = AppEnvironment.router
    private let shortcuts = AppEnvironment.shortcuts

    init() {
        // The language chosen in StarHash, before anything is drawn.
        AppLanguage.stored.apply()
        #if DEBUG
        if DebugLaunch.arguments.contains("-skipOnboarding") {
            UserDefaults.standard.set(true, forKey: PreferenceKey.hasOnboarded)
            // Seen too, so it does not cover the page a screenshot is after
            // (-note shows it anyway).
            UserDefaults.standard.set(true, forKey: PreferenceKey.hasSeenDeveloperNote)
            // And Show My Name's notice (-showMyNameNotice shows it anyway).
            UserDefaults.standard.set(true, forKey: PreferenceKey.seenShowMyNameNotice)
        }
        // Not "-appearance": a launch argument named after a key overrides
        // that key's saved value for the whole run.
        if let appearance = DebugLaunch.value(after: "-appAppearance") {
            UserDefaults.standard.set(appearance, forKey: PreferenceKey.appearance)
        }
        if DebugLaunch.arguments.contains("-nearbyHere") {
            UserDefaults.standard.set(true, forKey: Preferences.nearbyLocation.key)
        }
        // -paySplit: Split large payments on, for the parts' sheet, with
        // auto-verify, which it needs. -autoVerifyOn: auto-verify set up
        // alone, as the guide leaves it (`AutoVerify`'s keys), for Request.
        if DebugLaunch.arguments.contains("-paySplit") {
            UserDefaults.standard.set(true, forKey: Preferences.splitLargePayments.key)
        }
        if DebugLaunch.arguments.contains("-paySplit") || DebugLaunch.arguments.contains("-autoVerifyOn") {
            UserDefaults.standard.set(true, forKey: "autoVerifySetUp")
            UserDefaults.standard.set(Date.now.timeIntervalSince1970, forKey: "lastVerifiedAt")
            AppEnvironment.autoVerify.reload()
        }
        let owner = AppEnvironment.owner
        // -profile: a name and number, for the QR code's screens.
        if DebugLaunch.arguments.contains("-profile") {
            owner.setName("Shima Serein")
            owner.setNumber("0788123456")
        }
        // -twoSIMs [airtel]: -profile's number and a second SIM, on MTN
        // too or on Airtel, for the default SIM's screens.
        if DebugLaunch.arguments.contains("-twoSIMs") {
            owner.setNumber("0788123456")
            owner.useTwoSIMs()
            owner.setOtherNumber(DebugLaunch.value(after: "-twoSIMs") == "airtel" ? "0722123456" : "0791234567")
        }
        // Onboarding asks for the wallet; skipping it needs one. The wallet
        // comes after the numbers, so it leads as it does at launch.
        if DebugLaunch.arguments.contains("-skipOnboarding"), owner.chosenWallet == nil {
            owner.choose(.mtn)
        }
        if let wallet = DebugLaunch.value(after: "-wallet") {
            // "none" clears it, for onboarding as a fresh install sees it.
            owner.choose(Recipient.Network(rawValue: wallet))
        }
        if DebugLaunch.arguments.contains("-resetOnboarding") {
            UserDefaults.standard.set(false, forKey: PreferenceKey.hasOnboarded)
        }
        // -resetAutoVerify: auto-verify off, as on a fresh install.
        if DebugLaunch.arguments.contains("-resetAutoVerify") {
            AppEnvironment.autoVerify.turnOff()
        }
        // -receiveMessage <text>: the Process Carrier SMS action runs on it
        // at launch, as the automation would, with auto-verify set up first
        // and turned off again after when it was off before.
        if let message = DebugLaunch.value(after: "-receiveMessage") {
            DebugSMS.receive(message, sender: DebugLaunch.value(after: "-sender"))
        }
        #endif
        Self.useBrandTypeInNavigationBars()
        // Before launch finishes, so a tap that opened StarHash is heard.
        StarHashNotifications.shared.start()
        // Nearby's own file from before it was built from the payments:
        // nothing reads it now, and its places must not outlive it.
        try? FileManager.default.removeItem(at: URL.applicationSupportDirectory.appending(path: "StarHash/places.json"))
    }

    /// Navigation bar titles (Settings and its pages, a transaction) are
    /// UIKit's, outside SwiftUI's font environment: the page title's 21pt
    /// bold in Space Grotesk, scaled for the text size at launch up to 28.
    private static func useBrandTypeInNavigationBars() {
        let bar = UINavigationBar.appearance()
        let title = UIFont.starhash(StarHashMetrics.pageTitleSize, weight: 700)
        bar.titleTextAttributes = [.font: UIFontMetrics(forTextStyle: .headline).scaledFont(for: title, maximumPointSize: 28)]
        bar.largeTitleTextAttributes = [.font: UIFont.starhash(34, weight: 700)]
    }

    /// Whether StarHash has been in the foreground since it launched: the
    /// first time, work that can wait waits until the splash has gone.
    @State private var hasBeenActive = false

    /// The language chosen in Settings; the app is drawn afresh in it.
    @AppStorage(PreferenceKey.appLanguage) private var language = AppLanguage.system.rawValue

    var body: some Scene {
        WindowGroup {
            SplashGate {
                RootView()
                    // Text with no font of its own (list rows, fields) is in
                    // Space Grotesk too.
                    .font(.starhash(.body))
                    // In the language chosen, with its dates and numbers, and
                    // drawn afresh when it changes.
                    .environment(\.locale, (AppLanguage(rawValue: language) ?? .system).locale)
                    .id(language)
                    .environment(store)
                    .environment(AppEnvironment.owner)
                    .environment(AppEnvironment.autoVerify)
                    .environment(AppEnvironment.paying)
                    .environment(AppEnvironment.dialler)
                    .environment(AppEnvironment.peopleNearby)
                    .environment(AppEnvironment.requests)
                    .environment(AppEnvironment.tapToRequest)
                    .environment(router)
                    .environment(shortcuts)
                    .tint(Color.starhashPrimaryText)
                    #if DEBUG
                    .debugWidgetGallery()
                    #endif
                    .modifier(NotificationsFollowTransactions(store: store))
                    // A payment can pass its hour while StarHash is open.
                    // Leaving the foreground cancels the sleep, and that
                    // ends the loop rather than expiring payments once
                    // more on the way out.
                    .task(id: scenePhase == .active) {
                        guard scenePhase == .active else { return }
                        while true {
                            do { try await Task.sleep(for: .seconds(60)) } catch { return }
                            AppEnvironment.autoVerify.expireUnconfirmed()
                        }
                    }
            }
            // Here rather than on the app, which is built only once the
            // splash has settled, so a link that launched StarHash is heard.
            .onOpenURL { router.handle($0) }
            // Settings' Appearance, the splash included.
            .onAppear { AppAppearance.apply(.stored) }
            // Clair's renderer, when the Clair Mac app launched StarHash (debug builds only).
            .screensHost()
        }
        // Requests through the server, fetched while StarHash is away, with
        // a notification for each (`AnywhereRequests`).
        .backgroundTask(.appRefresh(AnywhereRequests.refreshTask)) {
            await AnywhereRequests.refresh()
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            // The Process Carrier SMS shortcut may have written while we
            // were in the background, and notifications may have been
            // turned on or off in the Settings app.
            if phase == .active {
                // A quick action chosen on the icon, and the menu as it now
                // stands (the wallet's balance code).
                QuickActions.performPending()
                QuickActions.update()
                // Counted as in use, once a day, by a random id alone; the
                // owner's listing, sent again when it is a week old; and a
                // photo change the server has not taken yet.
                AppEnvironment.serverSync.wake()
                // What a pushed request's notification follows.
                StarHashPush.shareSettings()
                store.reloadFromDisk()
                AppEnvironment.autoVerify.reload()
                AppEnvironment.autoVerify.expireUnconfirmed()
                // At launch, once the splash has handed over and the first
                // pages are built, so neither holds up the first frames.
                let wait: Duration = hasBeenActive ? .zero : .seconds(2.5)
                hasBeenActive = true
                Task {
                    try? await Task.sleep(for: wait)
                    await StarHashNotifications.shared.sync()
                }
                // Categories for what came in while away, by the rules and
                // then by the on-device model.
                Task {
                    try? await Task.sleep(for: wait)
                    await SmartCategories.run(on: store)
                }
            }
            if phase == .background {
                // The Buy widget shows the codes as they are now, and the
                // icon's menu dials the wallet chosen now.
                StarHashWidgetData.publish(shortcuts: shortcuts)
                QuickActions.update()
            }
            AppLock.shared.sceneChanged(to: phase)
        }
    }
}

private extension UIFont {
    /// Space Grotesk at a point on its weight axis (300 to 700). Asked for
    /// by name alone, UIKit gives the variable font's default, Light.
    static func starhash(_ size: CGFloat, weight: CGFloat) -> UIFont {
        let wght = 0x7767_6874 // the 'wght' axis tag
        let descriptor = UIFontDescriptor(fontAttributes: [
            .name: Font.starhashFamily,
            UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): [wght: weight],
        ])
        return UIFont(descriptor: descriptor, size: size)
    }
}

/// A payment dialled, settled or deleted: its reminder and the summaries
/// follow. A modifier of its own, so reading the transactions to watch them
/// ties this to them rather than the whole scene's content.
private struct NotificationsFollowTransactions: ViewModifier {
    /// Handed in: this sits outside the `.environment(store)` it would
    /// otherwise read.
    let store: StarHashStore

    func body(content: Content) -> some View {
        content.onChange(of: store.transactions) {
            Task { await StarHashNotifications.shared.sync() }
        }
    }
}

#if DEBUG
/// A carrier SMS handed to the Process Carrier SMS action as the
/// automation would, with auto-verify set up first and turned off again
/// after when it was off: `-receiveMessage <text>` at launch, or
/// `starhash://sms?text=<text>&sender=<name>` while StarHash runs
/// (`xcrun simctl openurl`), to follow a payment through its messages.
@MainActor
enum DebugSMS {
    static func receive(_ message: String, sender: String?) {
        let autoVerify = AppEnvironment.autoVerify
        let wasOff = autoVerify.status() == .off
        if wasOff {
            autoVerify.receive(AutoVerificationSample.message, sender: nil)
            autoVerify.finishSetUp()
        }
        Task { @MainActor in
            _ = try? await ProcessCarrierSMSIntent(message: message, sender: sender).perform()
            if wasOff { autoVerify.turnOff() }
        }
    }
}
#endif
