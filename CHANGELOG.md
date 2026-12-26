# Changelog

Every change people using StarHash would notice, newest first. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [Semantic Versioning](https://semver.org/spec/v2.0.0.html), as [RELEASING.md](RELEASING.md) applies them to the app.

A version's section starts as `Unreleased` when its release branch is cut and gets its date when it ships to the App Store. Release candidates (`v1.0.0-rc.1`), the builds on TestFlight, have no sections of their own: what they bring is in their version's.

## [Unreleased]

### Added

- People Nearby. StarHash users close by, with StarHash open, show up in a pill at the top of Pay ("Ariane is nearby"), which opens a radar of everyone around you; tap one and Pay becomes "Pay Ariane", without their number. You are seen only after you say yes, in a one-time intro or in Settings under Your SIMs.
- Ask for money. Request sits beside Pay (Settings › Pay & Buy › Beside Pay puts Balance back): type an amount, tap Request and pick someone nearby or anyone on StarHash. The person asked sees it on Pay and pays or declines in a tap, and a request is marked paid when the wallet's SMS shows the money came in. Only people in your Contacts can ask you. Your requests are on a Requests page at the top of Transactions.
- Requests to someone who isn't near you go through StarHash's server, sealed on the asker's iPhone so only the other person's iPhone can read them, with a notification for each one. They expire after 7 days, and Delete All Data cancels them.
- Bring Phones Together. Hold your iPhone to theirs, with StarHash open on both, to ask them for money or to pay them; on an iPhone that can measure it, People Nearby's radar shows where each person is.
- What's New for 1.1, shown once after the update.
- Money from a number your wallet's message hides (`*********998`) shows it in Transactions as the number it stands for, with +2507 or 07 in front: `+2507*****998` rather than `998`.
- Checking your balance with Pay's Balance button now teaches Siri Suggestions and Spotlight when you check it, so they can suggest Check Balance at the times you usually do.
- Request in Bulk. On Request's sheet, choose several people nearby or on StarHash, up to 10, give each their own amount (everyone starts at the amount typed), and send them all at once. The Requests page shows them together on one card, with how much has come in of the total. Remind asks the people still waiting again, at most once a day; a request you sent anyone has Remind too.
- Split large payments, a new setting under Pay & Buy, off until you turn it on. A MoMo to MoMo payment that costs less in parts is then sent as a few smaller ones: 300,000 as two of 150,000 costs 500 in fees rather than 1,500. Pay shows the parts and what they cost against one payment, and dials one part at a time, each with its own PIN, showing whether each is waiting for its SMS or confirmed; the whole amount can still go as one payment. Each part is its own transaction, marked Part 1 of 2 in Transactions, with the whole payment on its page.
- Hold the amount on Pay for Copy and Paste. Copy puts the plain number (`35000`); Paste takes `35000`, `35,000`, `RWF 35,000` or `35,000.00`, and shakes at anything else, such as a phone number.
- Buy comes with two more codes, EVP Charging Card (`*581#`) and RRA Enoti (`*562#`), added once to the codes you already have.

### Changed

- Asking for money, and Split large payments, need auto-verify on, since both are settled from your wallet's SMS. With it off, Request and the Split large payments switch say so and open its setup.
- A payment's page, and Verify once it confirms one, call the wallet's reference for it Transaction ID rather than Code.
- Transactions shows money received with a green arrow and amount, and a payment that failed in grey; money sent keeps the text colour.
- A long press on a number on a payment's page (the number or code, the transaction ID, the amounts and the balance) copies it.
- Request lists your contacts on StarHash first, under the search, and everyone else below them with Invite, which shares StarHash's App Store page. Their numbers are checked with StarHash's server as Request opens, which keeps none of them; the privacy policy says so.
- Request's title, as the list scrolls, blurs and fades away and comes back small at the top, over a soft fade the list runs under.
- The code on Hold Near sits straight on the sheet in both appearances, with nothing behind it: near black in light mode, white in dark mode.
- StarHash's server takes a number however it is written (+250, 250, 00250, 07 or without the 0), so one number is always the same number for Show My Name and requests.
- Holding your iPhone to theirs to ask for money offers Use Code Instead, and Tap Instead to go back, where it said Show Code and Hide Code.
- Choosing who to pay scrolls smoothly with a large address book: the list is worked out once per change rather than about twenty times, and no longer redrawn on every frame of a scroll.
- Typing your name on Profile no longer redraws your QR code at every letter, which restarted the tree's turn each time: it is drawn again once you pause, and the picture you share is made only when you tap Share Code.
- Transactions, Settings and Buy do less work as you use them: Transactions no longer regroups your whole history each time you open and close a payment, typing the other SIM's number no longer redraws all of Settings at each digit, and dragging a pinned code moves just that tile rather than redrawing all of Buy.
- When you pay someone again or scan their code, the top of Pay says who you are paying, their photo over "Pay Ariane", with a close button that goes back to paying anyone, where a small label sat under the amount.
- The notes on which SIM dials and on your name on StarHash are redrawn as a picture, a short bold title and one button, under a small title at the top.
- The amount on Pay is bigger, and shrinks only as far as a long amount needs.
- Onboarding is new, and says why StarHash exists. The launch animation comes to rest on a first page with the name and Continue, and Continue sends the mark up to become the star of *182#. That is what StarHash is there instead of, menu after menu; then it says the payment as you would, 5,000 RWF to Mama, over the one code StarHash dials for it, and hands you Pay to try: type an amount, pick someone, call, with one button at a time. Then it shows the rest as it looks in the app, a payment confirmed by its message, the Report, scanning, your codes and requests, which goes on by itself or as you swipe and tap. Nothing is dialled. Your QR code makes itself as you type your name and number, and once you allow contacts the list there turns into your own people, with their photos. The carrier, your QR code, your photo, Contacts, Nearby and notifications each have a screen to try too, with a haptic for everything you touch. Auto-verify's screen follows them: a payment is Pending, its message lands on it, and its status, code, fee and balance fill in. Its setup keeps its steps, and shows Shortcuts on a phone drawn as a hairline, with no dark frame.
- Choosing a code's symbol on Buy flips it over, then the symbols fold away smoothly, with the sheet's buttons staying put.
- The phone on Buy's call buttons is a cleaner handset.
- StarHash opens with its whole launch animation, where it often showed only the finished mark, and gets to Pay a little sooner.

### Fixed

- In dark mode, the pin you swipe a code on Buy to, and the marker on a payment's map, show their white glyph again: both were white on near white, and are grey there now.
- Swiping a code on Buy far enough to pin it moves the pin to the row's end of its button as the swipe catches, as Delete's trash does on the other side, where it stayed in the middle.

## [1.0.0] - Unreleased

The first release: pay with MTN MoMo or Airtel Money without typing USSD codes, and keep every payment in one place.

### Added

- The Report, rebuilt after reference designs and kept minimal. It opens with one sentence about the period: what you spent more on than usual (the same days of up to three periods before), how many fewer payments would get you back on track and what that would save; or that you spent less than usual. Then Total Spent with how it compares, the average a day, payments, money received and fees; Categories as a ring with each category's colour and icon, and Show More; your largest payments, each with its recipient's photo, initials or shop as in Transactions (a tap opens one); Payment Types as glass orbs for shops, people and what was bought, which drift and, at a tap, bring one to the middle with its figures; and By Day, a calendar of the period with a small icon under each day you spent on and your biggest day boxed (a tap on a day says what it came to; a year is twelve rows of dots, darker the more you spent). Its header is the back button and More, which holds the period (week, month or year), earlier and later periods, the category to narrow it to, and Export, which shares it as a PDF. The cards are outlined, as Settings' are, each with its name inside at the top, one large sentence, and a grey line of detail at its foot; a long summary steps down a size rather than fill the screen, and no word is left alone on its last line.
- Confirmation sheets end in what came of them, on a ring of green or red light from their icon that moves like liquid (not with Reduce Motion): Verify turns into Confirmed in green (with the fee, code and balance the message filled in) or Failed in red, Turn Off Auto-verify into Turned off, and Keep SIM into the SIM kept, each with Done.
- Transactions opens on its chart again: what you spent this week, month or year with money received and fees, chosen with the W M Y control where the title was, above every transaction by month. The Report and search stay beside it.
- Gifts, a new category, found by itself for gift shops and florists.
- A person with no photo wears a silhouette (DiceBear's Shadows) in place of the person or phone icon: on Profile, and for a number with no name. Who wears which is drawn at random on each iPhone, and each person keeps theirs.

- Show my name: typing a number to pay that belongs to someone on StarHash shows their name in place of the carrier, and their photo (or initials) in place of the phone. Your own name and numbers are shown the same way unless you turn it off in Settings, under Your SIMs; StarHash's server keeps each number only as a keyed hash. People already set up are told once, and the privacy policy says so.
- A Third-Party Trademark Notice in Licences: whose names and logos StarHash shows (MTN, MoMo, Airtel, Apple's and others), only to say which wallet or service something is for, and that StarHash is not tied to any of them.
- A long press on a transaction, as iOS's own lists do: a confirmed one lifts a preview of its details over the dimmed list, and a tap on the preview opens them; one still pending or failed lifts itself, with Verify, Mark as Failed, Pay Again and Delete in groups under it. A transaction turns grey from edge to edge while it is pressed.
- Licences, in About StarHash: StarHash's own PolyForm Noncommercial licence, then everything it is built with as a list, each by its name, version and licence, opening a page of its own with its source and the licence's full text (today Space Grotesk, under the SIL Open Font License), and a note on the carriers' trademarks.
- Your photo with your QR code: people who scan it see your photo beside your number (a photo saved in their Contacts comes first). It is kept on StarHash's new small server under a random id, never with your number, and removing your photo deletes it there. StarHash also counts how many people use it, by a random id once a day; the privacy policy says so.
- Two SIMs: say so in Settings and give the other number, and money between your own SIMs is filed under Your own accounts, counted as neither spent nor received. The other number is part of your profile: Profile shows and changes it, the backup carries it, and Settings asks for it only until it is in, putting the keyboard away once it is. Your first number typed again as the other is refused, in Settings and on Profile, with a line saying so. Going back to one SIM asks which one you keep; the wallet follows the SIM kept. With both numbers in, you choose the default SIM, on one carrier or two: in Settings' Default SIM, or in Pay's wallet menu, which lists each SIM with its wallet and number. Your QR code carries the default SIM's number, and payments use its wallet's codes, so a scanned number on the same carrier is sent to on its own network and one on the other carrier across networks. Two SIMs on different carriers give both wallets, and auto-verify and notifications speak of both carriers' messages. The first time you change the default SIM, a sheet shows how to make it the iPhone's default voice line, which is the one iOS dials codes from. A scanned number that is not a Rwandan mobile number, whose carrier StarHash cannot tell, is no longer offered for payment.
- A Nearby suggestion passed over five times in a row stops being suggested; picking it keeps it, and paying it any other way brings it back.
- Money paid to MTN itself shows as bought: bundles and packs (by MTN Rwandacell, Voice Pack MTN, Data Bundle MTN) and airtime, from MoMo's own messages. Topping up MoMo's virtual card, or taking money back off it, shows as a move between your own accounts and counts as neither spent nor received; a new category, Your own accounts, does the same for any payment you mark.
- MTN Virtual Card (*182*2*6#) is one of Buy's built-in codes, added once to lists saved before it.
- Scan to Pay: the scan button on Pay reads a merchant's MoMo QR code or a friend's StarHash code, and Pay dials them with no recipient screen, the amount filled in when the code carries one. Photos reads a code from a picture. A code other than StarHash's (a MoMo USSD code, a merchant's sticker, a bare number) shows as its number or code alone, with no picture, since it says nothing more.
- Your own QR code, for others to scan and pay you: your name and number, asked for in onboarding and kept in Settings' new Profile, with your photo. It makes itself in front of you as you type, in onboarding, on Profile and in the scanner's My Code: every digit and letter throws more of it out from the little tree in its middle, and the last digit finishes it. The tree is read off your own number and name: a branch for each digit, as long as the digit, and a bigger tree the longer your name. The code lies flat, ready to scan; a tap stands the tree up, turning slowly, and another lays it flat again. Share Code sends StarHash's own version of it, with the mark in the middle.
- Purchases of airtime, bundles, electricity, water and TV show as bought rather than sent, and payments sort into categories, by their names and, with Smart categories, by Apple Intelligence.
- Scam warnings: a message that looks like MoMo's but comes from someone's own number, or asks for money back, is never logged, and a notification warns you before you send anything back.
- Export and import: everything StarHash keeps as one file, in Settings' Your Data.
- A long press on StarHash's icon offers Scan to Pay, Balance (for your wallet), Buy and Transactions, in the language chosen in StarHash.
- Widgets, four of them after the owner's reference: Buy, tiles that dial your codes, two (small) or four (medium), which you choose in Edit Widget (any left unchosen show Buy's next codes), and Quick Pay, a Pay pill with Scan and Balance under it (small) or Scan, Balance, Buy and Transactions (medium). Scan to Pay stays in Control Center.
- English, French and Kinyarwanda, chosen in StarHash's own Settings (Language) and changed at once, dates and month names included. The widgets and iOS's own prompts keep the iPhone's language.
- What's New: the first launch after an update shows what the version brought, with a video of each new feature. It shows once, and never on a fresh install.
- Auto-verify reads MoMoAdvance's messages: when MTN's overdraft pays for a payment, its access fee joins that payment's fee, on a row of its own in the payment's details.
- Verify replaces Mark as Confirmed: paste the wallet's message for a payment, and StarHash confirms it (or marks it failed) only if the message is that payment's, with its real fee, reference and balance. Confirm Without Message stays as the last resort.
- Support on Ko-fi, in Settings' More, and Buy Shima a coffee in the developer's note, each opening Shima's Ko-fi page in the browser. StarHash stays free.
- Pay: type an amount, pick a contact, a recent recipient, a number or a merchant code, and StarHash dials the wallet's code. The PIN is only ever typed into the wallet's own prompt.
- MTN MoMo and Airtel Money, chosen during onboarding and switched from Pay.
- Buy: the codes dialled often (pending approvals, cash out, bundles), one tap each, with up to eight pinned to the top.
- Nearby: an opt-in suggestion of the numbers and codes paid at the place you are in.
- Activity: every payment by day, week, month or year, with a chart, search and each payment's details.
- Auto-verify: a Shortcuts automation passes the wallet's SMS to StarHash, which confirms each payment with its fee, reference and new balance, and fails one no message confirms within the hour.
- Notifications: reminders for pending payments, word of confirmed and received money, and weekly and monthly summaries, each chosen in Settings.
- Face ID lock, an Appearance setting (System, Dark or Light), and Shortcuts and Siri actions.
- No account and no tracking: payments stay on the iPhone and never reach StarHash's small server.

### Changed

- Turn Off Auto-verify's sheet opens with auto-verify's icon, which the red light turns into Turned off's in the same place. Turned off keeps the card of what stops working, says how to turn it on again, and leaves no empty space above Done.
- Buy no longer comes with Gwamon' Pack (*154*0#). A list you have changed keeps it until you delete it.
- Dark mode's page is a deeper near black, #101010, on every screen, sheet, widget and drawing, and the launch screen.
- What's New's videos show StarHash in the appearance you use, dark in dark mode and light in light mode, and auto-verify's setup shows Shortcuts as light or dark as the app, with StarHash's own icon on the shortcut.
- Buttons, the report's bars and onboarding's symbols are lit the same way in light and dark mode, lighter at the top and deeper at the foot, so the near black and the near white read as one kind of thing.
- Auto-verify's setup shows Shortcuts larger, filling the room between the progress bar and the buttons, its corners on the screenshot's own curve so nothing is cut off, and its steps in an outlined card as Settings' are.
- Pay's place in the tab bar is the StarHash mark, and Transactions' is a receipt, in place of the hash and the clock, on Quick Pay's widget, the icon's quick actions, onboarding and What's New too. The bar's icons are drawn to look one size, and are outlined but for the page showing, whose icon is filled, the mark among them.
- Every word on the widgets is one size, the Pay pill's as the tiles'; a long code name is cut short rather than shrunk.
- A transaction's status is its word alone, with no dot before it, and every status takes one of three colours: green confirmed, yellow pending, red failed. Confirmed is green on a transaction's page, a failed payment's badge in the list is filled red as a pending one's is yellow, auto-verify's ticks are green once it works, and Settings shows auto-verify waiting for its first message in amber and not hearing for a week in red.
- Every icon is now from Keyline Icons, filled where StarHash showed a filled icon and in lines where it showed an outline; Licences lists Keyline Icons under the MIT License.
- StarHash drops its green: buttons, the mark, the splash, switches, charts and the empty-state drawings are near black in light mode and near white in dark. The drawings lose their trailing cords and "look here" strokes, and Shima's note is a black note over the light app (a white one over the dark), only as tall as its letter, with more room between its parts.
- Activity is now Transactions: its tab, the page's title, the icon's quick action, Quick Pay's widget, onboarding and the terms.
- Profile's numbers sit in an outlined box, as Settings' cards and a transaction's details do.
- Balance on Pay, Cancel on Move and Scale and Maybe Later in onboarding are clear Liquid Glass, with no colour; only sheets are tinted.
- Report's header no longer slides a little to the left once the page has opened.
- Activity groups each month's transactions by day (Today, Yesterday, Mon, Oct 20), each row giving its time.
- Tapping your photo on Profile opens a sheet: Take Photo, Upload Photo or View Photo. Move and Scale has Cancel beside Choose.
- A photo you pick for your profile opens on a Move and Scale screen first: pinch to resize, drag to frame it in the circle, then Choose.
- With two SIMs, Profile shows both numbers side by side in one box.
- Pending payments are yellow again, beside red for failed and green for confirmed.
- The tab bar is a little shorter, so its highlight sits the same distance from every edge.
- Onboarding's screens change visibly: the screen before drifts up into a blur as it fades, and the new title and line rise in word by word.
- Onboarding asks for your photo after your name and number, for the people who scan your code. On "Confirm payments automatically", Set Up and Maybe Later sit side by side where Set Up was.
- Activity's transactions and the recipient list have a line under each row, from where its words start to where they end. Report's title and its week, month and year control sit up beside the back button, and the recipient screen's Total sits where the tab bar does.
- Buy's codes and pinned tiles are outlined cards, as a transaction's details and Settings are.
- Pay: the wallet's logo sits on its own above the keypad, Balance is a Liquid Glass button in light and dark, and a number saved with no name shows the StarHash mark where a "#" was.
- The developer's note is in StarHash's green, with deep green words, so it stands apart from the page under it.
- Activity lists every transaction by month under a large title, each with the same tile the recipient list uses (a contact's photo, their initials, a shop for a merchant, or the carrier's logo for airtime and bundles), and its number, date, time and status. The spending summary and chart move to a Report page, from the chart button beside search.
- A transaction's page puts its picture, name, date and amount down the middle, its details in outlined cards grouped by what they say (the category a menu under Status), and Pay Again, Verify, Mark as Failed and Delete in one list.
- Settings' cards are outlined, with each section's title above its card, shorter rows and even margins on both sides. Every separator in the app is a solid line.
- A new look after the owner's references: a white page in light mode and #171717 in dark, #F5F6F5 and #262626 for what is filled, hairline outlines, and StarHash's green #64D27B with the deep green #091D11 on it for buttons, switches, the chart and the mark; red stays only for deletes and failures. The QR code icon is redrawn.
- A new look: a #F2F3F6 page with white cards in light mode, black with #171717 cards in dark, and the green #00D957 as the accent and the brand, on the buttons, switches, chart, tab bar, app icon and launch. Cards and lists are flat; Liquid Glass stays on the tab bar, the header buttons, sheets and Buy's call buttons. Status colours: green for money in, yellow for pending, blood red for money out and deletes.
- Settings' rows each have a green icon; a row's description shows when you tap its icon, and hides at the next tap.
- StarHash's own icons everywhere: one soft, rounded set drawn for the app, in place of the system's symbols, in the tab bar, buttons, menus, Settings, Buy's codes and the widgets.
- Profile, My Code, the empty screens and a few sheets drop their explanatory lines, leaving the titles; onboarding keeps a line under each title.
- Onboarding's number screen lines up with the screens around it, and Continue moves on with or without a number.
- Activity's period control offers the week, the month and the year; the day is gone.
- Auto-verify's automation step asks only to turn the StarHash SMS automation on, and the setup's pictures are smaller, so each step fits without scrolling.
- Pay's wallet switcher is now the logo above the keypad, where RWF was.
- Buttons with words show the words alone, without an icon: Balance, Delete, Share Code, Photos, My Code, Dial, Unlock and the transaction's category.
- The recipient screen's Total floats over the list as Liquid Glass, clear of the rows in light mode.
- Every notification is on to begin with, Confirmed payments and Money received included.
- A new launch animation: a stroke sweeps round the screen, and as it lands the StarHash star snaps together out of a dot.
- New drawings for the empty screens, hand-drawn in the accent's greens.
- A number saved in your Contacts always shows under the name you saved it with.

### Fixed

- In French and Kinyarwanda, the labels over cards and lists (This year, Location, Recent, Contacts, Saved and the others), Payments under a count, a transaction's status, a merchant code's name beside its number, and what VoiceOver says for the round header buttons, Profile's fields, the auto-verify guide's pictures and Pay's announcements are in your language rather than English. VoiceOver no longer offers Show contact details on rows that have none.
- Export and Import say when something goes wrong: a file that couldn't be made or saved, or one that couldn't be opened, now gets an alert and an error buzz, rather than nothing or the success buzz. A backup from a newer StarHash says to update StarHash first, rather than that it isn't a StarHash file, and a backup that brings only your profile says so, rather than that everything was already here.
- The tab bar no longer sits over Pay's Balance and Pay buttons: on iPhones with a Home button the pages now leave room for the bar where it actually sits, and at large text sizes on a short screen the keypad's keys get shorter rather than pushing the buttons under it.
- The widgets' taps and Scan to Pay in Control Center work again: Pay, the scanner, Balance and Buy's codes did nothing in the release build (TestFlight and the App Store), and opened StarHash without going where the tap said in the dev build.
- Siri understands StarHash's phrases in French: "Payer avec StarHash", "Voir mon solde dans StarHash" and the others. Before, an iPhone set to French had only the English ones.
- Process Carrier SMS is no longer offered to Siri, in Spotlight or on the Action button, where it only asked for a message's text: it is the auto-verify shortcut's action, and stays one in Shortcuts.
- Verify's Confirmed and Keep SIM's SIM kept now fit their sheet: the tick no longer sits under the grabber with the amount shrunk, and the sheet keeps one height from the question to Done.
- A payment reminder no longer says StarHash marked a payment failed when it did not: for a payment dialled before auto-verify was set up, which never fails for want of a message, or after auto-verify is turned off. It asks whether the payment went through instead.
- With Enable contacts off, StarHash no longer reads your contacts to decide whether to keep where you paid a number, and lets go of the ones it had read.
- A change to your photo, or its removal, that did not reach StarHash's server (offline, say) is sent again the next time StarHash opens, Delete All Data included, so a removed photo is deleted there. An iPhone restored from a backup keeps the key that can change or delete it, and one restored before now gives the photo a new id rather than being refused.
- A Show My Name listing not sent again for 45 days, from a lost iPhone or a deleted app, is now deleted from StarHash's server each night, as the privacy policy says, rather than only left out of lookups.
- A payment whose message came while the iPhone was still locked after a restart no longer shows twice, once pending and once confirmed: the message now confirms the payment once StarHash can read its history.
- Delete All Data now takes your name off Show My Name on StarHash's server. It stayed listed there for up to 45 days, though the privacy policy says removing your numbers deletes them.
- A payment auto-verify marked failed after an hour with no message, then confirmed by a message that came late, now says it went through, when payment notifications are on. Until now the last word was that it didn't.
- A contact's number abroad or a landline is no longer offered for payment: it would have been dialled as an MTN number. The rule a scanned code already followed now holds everywhere.
- The weekly and monthly summaries no longer count money moved between your own accounts as a payment ("You sent 0 RWF in 1 payment").
- The mark in the tab bar fades to its new colour with the other icons when the appearance changes, and its triangle is outlined with the rest of it when Pay is not showing.
- The auto-verify shortcut's action named an older build of StarHash, so Shortcuts could not find the app behind it; it is now made for it. Add Shortcut opens Shortcuts on it straight away again, and it arrives with StarHash's icon.

- Shima's note at the end of onboarding slides up over Pay, as a sheet does, rather than appearing all at once.
- The launch animation's mark is gone before the app shows, rather than fading out over Pay.
- A sheet's close, confirm and Edit buttons show in light mode, as grey glass instead of white glass lost on the white sheet. A long press on one of Buy's codes opens its menu under it from the left edge, as a transaction's does, instead of centred over it.
- Your own accounts follow your numbers: changing either SIM's number or your name, going back to one SIM, or importing a backup files the payments between your SIMs afresh, and a payment that is no longer between them leaves Your own accounts. A category you picked yourself stays as you picked it. The other SIM's number is kept only once it is whole, and with one SIM, a number on the other carrier than your wallet says how to fix it: change your wallet, or set Two SIMs.
- Tapping a StarHash notification opens the app again, on what it is about.
- Onboarding sets up auto-verify's shortcut and automation again, on its last screens, a replay included, instead of skipping them when auto-verify had been set up before.
- This Week runs Monday to Sunday and holds all of the week's payments, today's included, whatever region the iPhone is set to; on a Sunday it held only that day where weeks start on Sunday.
- Onboarding's auto-verify screen keeps Set Up level with Continue on the screens before it.
- The auto-verify guide has a step of its own for making the automation in Shortcuts (the one the shared shortcut was meant to bring on iOS 27 never appeared), and auto-verify waits for a real message through it before failing any payment on its own, so a missing automation no longer fails payments that went through.
- Auto-verify reads more MTN MoMo messages: payments through MoMo's partners (airtime, banks, savings) under the partner's own name, transfers whose message leaves out the number, and refunds.

[Unreleased]: https://github.com/devbyshima/starhash/compare/release/1.0...main
[1.0.0]: https://github.com/devbyshima/starhash/tree/release/1.0
