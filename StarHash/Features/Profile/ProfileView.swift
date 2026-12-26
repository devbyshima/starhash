import StarHashKit
import SwiftUI

/// Settings' Profile, everything down the middle: the owner's photo (tap
/// it to choose one), their name large under it and typed in place, their
/// number (and their other SIM's, when they have two), and the QR code others
/// scan to pay them, which follows what they type and stands up as the
/// voxel tree at a tap, with Share under it once it is whole. Kept on the
/// iPhone, in Settings' preferences and the photo's own file; only the
/// photo, which goes with the code, reaches StarHash's server.
struct ProfileView: View {
    @Environment(Owner.self) private var owner
    @FocusState private var editsName: Bool
    @State private var typing = CodeTyping()

    private var recipient: Recipient? { owner.codeRecipient }

    var body: some View {
        ScrollViewReader { scroll in
            page.onChange(of: typing.field) { _, field in
                // What is being typed to the top, so the code it makes is
                // seen over the keyboard.
                let part: Part = switch field {
                case .name: .name
                case .number: .number
                case nil: .top
                }
                withAnimation(.smooth(duration: 0.35)) { scroll.scrollTo(part, anchor: .top) }
            }
        }
    }

    private enum Part { case top, name, number }

    private var page: some View {
        ScrollView {
            VStack(spacing: 0) {
                ProfilePhotoPicker(size: 120)
                    .padding(.top, 8)
                    .id(Part.top)

                nameField
                    .padding(.top, 18)
                    .id(Part.name)
                    .onChange(of: editsName) { _, editsName in
                        guard editsName || typing.field == .name else { return }
                        withAnimation(.smooth(duration: 0.35)) { typing.field = editsName ? .name : nil }
                    }

                ProfileFields(showsName: false, centred: true, showsOtherSIM: owner.usesTwoSIMs, typing: $typing)
                    .frame(maxWidth: 360)
                    .padding(.top, 20)
                    .id(Part.number)

                VStack(spacing: 18) {
                    OwnerCodeView(typing: typing)
                        .frame(maxWidth: typing.field != nil ? 220 : 340)
                    if let recipient {
                        MyCodeShareButton(recipient: recipient)
                            .buttonStyle(.starhashPrimary)
                            .disabled(typing.isBetweenNumbers(from: recipient))
                            .frame(maxWidth: 360)
                            .transition(.scale(scale: 0.96).combined(with: .opacity))
                    }
                }
                .padding(.top, 22)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, SettingsLayout.screenMargin + 6)
            .padding(.bottom, 30)
            .animation(.smooth(duration: 0.3), value: recipient)
        }
        .scrollDismissesKeyboard(.interactively)
        .starhashSoftEdge()
        .starhashReadableScrollContent()
        .background(Color.starhashBackground.ignoresSafeArea())
        // The page is its own title: the bar keeps only the back button.
        .navigationTitle(String(starhash: "Profile"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1) }
        }
    }

    private var nameField: some View {
        TextField(
            String(starhash: "Your name"),
            text: Binding(get: { owner.name }, set: { owner.setName($0) }),
            prompt: Text("Your name").foregroundStyle(Color.starhashTertiaryText),
            axis: .vertical
        )
        .starhashFont(34, weight: .bold, relativeTo: .largeTitle)
        .foregroundStyle(Color.starhashPrimaryText)
        .multilineTextAlignment(.center)
        .lineLimit(1...2)
        .focused($editsName)
        .textContentType(.name)
        .textInputAutocapitalization(.words)
        .submitLabel(.done)
        .onChange(of: owner.name) { _, typed in
            // A return ends the name rather than starting a line.
            if typed.contains("\n") {
                owner.setName(typed.replacingOccurrences(of: "\n", with: ""))
                editsName = false
            }
        }
        .accessibilityLabel(String(starhash: "Your name"))
    }
}
