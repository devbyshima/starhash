import StarHashKit
import SwiftUI

/// The first-run flow: screens on the plain page, each a bold title, a
/// stage to play with and a button (`OnboardingPage`), after the owner's
/// reference, where the app shows itself working and is then handed over.
/// What a stage shows is the app's own views, used in the app's own order
/// (`OnboardingDemo`), and answers a touch with a haptic. Calls `onFinish`
/// after the last one.
///
///   0. `OnboardingStory`: the splash the launch runs on into, the menus
///      StarHash is there instead of, why it exists, Pay, and everything
///      else it does, each to try.
///   1. `OnboardingWalletPage`, which wallet pays (MTN MoMo or Airtel Money).
///   2. `OnboardingNumberPage`, the owner's name and number, for their own
///      QR code, which grows as they type. Continue moves on without them.
///   3. `OnboardingPhotoPage`, the owner's photo, shown to whoever scans
///      their code. Continue moves on with or without one.
///   4. `OnboardingContactsPage`: the recipient list, its numbers turning
///      into names, before its prompt, and the owner's own contacts and
///      their photos in it after a yes.
///   5. Nearby, before the location prompt: a map to walk about. After
///      Contacts, since Nearby leaves contacts out.
///   6. Notifications, before theirs: StarHash's own dropping in, each
///      opening the page it opens in the app.
///   7. Auto-verify: a payment confirmed as its message lands on it, its
///      fee and balance filling in. Set Up goes on to the setup itself, Maybe
///      Later finishes. Last, since setting it up leaves for Shortcuts.
///   8. The setup: `AutoVerificationGuide`'s steps (add the shortcut, make
///      the automation, check it works) as onboarding's own last screens,
///      offered every time, a replay included, so the shortcut and the
///      automation can always be set up from here.
///
/// The screen reached is saved by name as it changes (`FirstRun`), so a
/// flow left unfinished opens again where it was left; finishing clears it.
struct OnboardingView: View {
    let onFinish: () -> Void

    @Environment(Owner.self) private var owner
    @AppStorage(Preferences.nearbyLocation) private var nearbyLocation: Bool
    @AppStorage(PreferenceKey.hasSeenDeveloperNote) private var hasSeenDeveloperNote = false
    /// The screens are `FirstRun.Screen`'s, in its order. Both wallets'
    /// messages can be read, so everyone sees auto-verify and its setup.
    @State private var current: FirstRun.Screen
    /// The screens on their way out, still drawn under the next.
    @State private var outgoing: [FirstRun.Screen] = []
    /// The one it opened on, which has nothing to wait for.
    private let first: FirstRun.Screen

    init(onFinish: @escaping () -> Void) {
        self.onFinish = onFinish
        first = OnboardingLaunch.initialScreen ?? FirstRun.savedScreen()
        _current = State(initialValue: first)
    }

    /// The wallet picked on the wallet screen, MTN MoMo until then.
    private var chosenWallet: Recipient.Network { owner.wallet }

    var body: some View {
        ZStack {
            Color.starhashBackground.ignoresSafeArea()
            ForEach(outgoing + [current], id: \.self) { screen in
                page(screen)
                    .modifier(OnboardingPassage(isLeaving: screen != current, isFirst: screen == first))
                    .transition(Self.isOwn(screen) ? .blurOutUp : .identity)
            }
        }
        .onChange(of: current, initial: true) { _, screen in FirstRun.save(screen) }
    }

    @ViewBuilder private func page(_ screen: FirstRun.Screen) -> some View {
        switch screen {
        case .story:
            OnboardingStory(onContinue: advance)
        case .wallet:
            OnboardingWalletPage(onDone: advance)
        case .number:
            OnboardingNumberPage(onDone: advance)
        case .photo:
            OnboardingPhotoPage(onDone: advance)
        case .contacts:
            OnboardingContactsPage(onDone: advance)
                .environment(\.onboardingWallet, chosenWallet)
        case .nearby:
            nearby
        case .notifications:
            notifications
        case .autoVerify:
            autoVerify
        case .setup:
            // The setup in full, in its own navigation bar: back steps
            // back through it and then to the screen before, close
            // skips it. Done or closed, onboarding ends, set up or not
            // (Settings can switch it on later).
            NavigationStack {
                AutoVerificationGuide(onClose: finish, onLeave: goBack, onDone: finish)
            }
        }
    }

    /// Auto-verify's setup is not an `OnboardingPage`: it comes and goes
    /// whole.
    private static func isOwn(_ screen: FirstRun.Screen) -> Bool {
        screen == .setup
    }

    /// Where you pay, remembered on the phone. Precise location only: an
    /// approximate grant (or a refusal) leaves Nearby off and moves on,
    /// with no alert in the middle of onboarding.
    private var nearby: some View {
        OnboardingPermissionPage(
            title: "Find your shops nearby",
            line: "Where you pay stays on your iPhone.",
            ask: {
                guard !nearbyLocation else { return true }
                guard await SettingsLocationAccess.shared.request(), PaymentLocation.isAuthorized else { return false }
                nearbyLocation = true
                return true
            },
            onDone: advance
        ) {
            OnboardingNearbyStage()
        }
        .environment(\.onboardingWallet, chosenWallet)
    }

    /// Reminders and summaries. Asks iOS, then moves on whatever the
    /// answer; which ones come is chosen later on the Notifications page.
    private var notifications: some View {
        OnboardingPermissionPage(
            title: "Keep up with payments",
            line: "Choose which ones come in Settings.",
            ask: { await StarHashNotifications.shared.requestAuthorization() },
            onDone: advance
        ) {
            OnboardingNotificationsStage()
        }
    }

    /// Not before a system prompt, so it has a way past: the two share
    /// Continue's place and height.
    private var autoVerify: some View {
        OnboardingPage(
            title: "Confirm automatically",
            line: String(starhash: "Every \(chosenWallet.messagesName) message confirms its payment.")
        ) {
            OnboardingAutoVerifyStage()
        } actions: {
            HStack(spacing: 12) {
                Button("Set Up", action: advance)
                    .buttonStyle(.starhashPrimaryGlowing)
                Button("Maybe Later", action: finish)
                    .buttonStyle(.starhashSecondary)
            }
        }
        .environment(\.onboardingWallet, chosenWallet)
    }

    /// Done: the next launch starts on the tabs, and a later replay from
    /// the first screen. Shima's note is owed again, so it opens over Pay
    /// (`RootView`), and again on the next launch if the app is quit first.
    private func finish() {
        FirstRun.save(nil)
        hasSeenDeveloperNote = false
        // The two weeks before the note asking for a rating start now.
        ReviewNote.startClockIfNeeded()
        onFinish()
    }

    private func advance() {
        guard let next = current.next else { return finish() }
        go(to: next)
    }

    private func goBack() {
        guard let previous = current.previous else { return }
        go(to: previous)
    }

    /// The one here stays until it has left, under the one coming in.
    private func go(to next: FirstRun.Screen) {
        let last = current
        withAnimation(.smooth(duration: 0.45)) {
            outgoing.removeAll { $0 == next }
            if !Self.isOwn(last) { outgoing.append(last) }
            current = next
        }
        Task {
            // Taken down once the next has settled, not while it moves.
            try? await onboardingPause(OnboardingPassage.duration + 0.15)
            if last != current { outgoing.removeAll { $0 == last } }
        }
    }
}

// MARK: - Shared pieces

/// Colours used only by onboarding.
enum OnboardingPalette {
    // The iPhone's own keypad and menus, which StarHash is there instead
    // of: iOS's colours, not StarHash's.
    static let phoneText = Color(uiColor: .label)
    static let phoneKey = Color(light: .init(white: 0.9), dark: .init(white: 0.2))
    static let phoneCall = Color(uiColor: .systemGreen)
    static let phoneLink = Color(uiColor: .systemBlue)
}

// MARK: - Launch arguments

/// `-onboardingPage 0...8` (DEBUG, with `-resetOnboarding`) starts on that
/// screen: the story, the wallet, the number, the photo, Contacts, Nearby,
/// notifications, auto-verify, its setup. Without it, onboarding starts
/// where it was left.
@MainActor
enum OnboardingLaunch {
    /// `-onboardingPage <n>`: the nth screen, counted from 0.
    static var initialScreen: FirstRun.Screen? {
        #if DEBUG
        guard let page = DebugLaunch.value(after: "-onboardingPage").flatMap(Int.init) else { return nil }
        let screens = FirstRun.Screen.allCases
        return screens[min(max(page, 0), screens.count - 1)]
        #else
        return nil
        #endif
    }

    /// Whether the app opens on onboarding's own splash, which the launch
    /// splash leaves its mark to.
    static var opensOnSplash: Bool {
        #if DEBUG
        if DebugLaunch.value(after: "-onboardingStory") != nil { return false }
        #endif
        return !UserDefaults.standard.bool(forKey: PreferenceKey.hasOnboarded)
            && (initialScreen ?? FirstRun.savedScreen()) == .story
    }
}
