# Features

A tour of what StarHash does, screen by screen. For the codes it dials see [Codes and fees](codes-and-fees.md), and for the SMS automation see [Auto-verify](auto-verify.md).

- [Getting around](#getting-around)
- [Onboarding](#onboarding)
- [Pay](#pay)
- [Choosing a recipient](#choosing-a-recipient)
- [Buy](#buy)
- [Transactions](#transactions)
- [Transaction details](#transaction-details)
- [Nearby](#nearby)
- [Settings](#settings)
- [Shortcuts, Siri and links](#shortcuts-siri-and-links)
- [Look and feel](#look-and-feel)

## Getting around

A floating glass tab bar holds Transactions on the left, Pay in the middle and Settings on the right. The round button at the top left of Pay switches the middle place to Buy and back, and the bar remembers whichever showed last. The bar shrinks while a page scrolls down and steps aside for pushed screens and search. Every press is felt, and page changes play a short haptic of their own.

## Onboarding

Picked up where you left off:

1. Why StarHash exists. The launch splash settles into the first page: the mark, StarHash and Continue, which turns the mark into the star of *182#. First what it replaces: *182# on the iPhone's keypad and the carrier's menus, one over the other (a tap skips them). Then the payment as you would say it, over the one USSD code StarHash dials for it, then Pay to try, with the keypad, Select a recipient and the call prompt; on the keypad, and once a code is scanned, the button at the foot is Pay itself, in Continue's place. Then the rest of StarHash on one wall, each piece as it looks in the app: a Pending payment its message confirms, the Report, the scanner, Buy's pinned codes and requests. It goes from one to the next by itself; swipe, tap a piece or press Continue to go yourself. Nothing is dialled.
2. Your wallet: MTN MoMo or Airtel Money.
3. Your name and number, for your own QR code, which makes itself as you type (see My Code) and lies flat, ready to scan (Continue moves on without them too).
4. Your photo, shown to whoever scans your code (Continue moves on without it too).
5. Contacts, so you can pick who to pay: the list you will pick from, its numbers turning into names. Once allowed, it turns into up to four of your own contacts, those with a photo first, and waits for Continue. With no one to pay in your contacts, or a no, the stand-ins stay.
6. Nearby, which asks for your location, with a small map to walk about: reach a shop and it is suggested, as on Select a recipient.
7. Notifications, for reminders and summaries: the ones StarHash sends, each opening what it opens in the app.
8. Auto-verify: a payment waiting for its SMS, confirmed as the message lands on it. Set Up goes on to its setup, Maybe Later finishes.
9. The setup itself: add the shortcut, turn on its automation, and check it works. It is offered on every run through onboarding, a replay included.

Each permission screen has one button, Continue, which opens the system prompt. A short note from the developer opens over Pay when onboarding ends, and a single note two weeks later asks for a rating.

## Pay

- A large amount on a 3 by 4 keypad, in whole francs up to 10,000,000 RWF. Holding delete clears it.
- Hold the amount for Copy and Paste. Copy puts the plain number (`35000`); Paste takes `35000`, `35,000`, `RWF 35,000` or `35,000.00`, and shakes at anything else, such as a phone number.
- **Pay** opens the recipient screen. Tapped with nothing typed, the amount shakes and the phone beats twice, like a heartbeat.
- **Balance** dials your wallet's balance code.
- The wallet pill just above the keypad shows your wallet's logo and switches between MTN MoMo and Airtel Money.
- The scan button at the top right opens the QR scanner (below).

## Scan to pay

The scanner reads a merchant's MoMo QR code (its USSD code, a `tel:` link or the EMV payload Rwanda's merchant codes carry), a friend's StarHash code, or a bare number or merchant code. Whoever it names waits under the amount, with the amount filled in when the code carries one, and Pay dials them straight away, with no recipient screen. A code that is not a payment code says so, and scanning goes on. **Photos** reads a code from a picture, and the torch helps in the dark.

**My Code** shows your own code for someone else to scan: a `starhash://pay?to=...` link, so the iPhone's own Camera opens StarHash on it too. It needs your number, given in onboarding or in Settings' **Profile**. Both show the code flat, ready to scan; a tap swings it round into a little tree of blocks on a board, turning slowly, and another lays it flat again. The code makes itself as you type, there and in onboarding: from three corners and a field of dots, every digit of the number and letter of the name sends leaves swirling out from the tree, which land as more of the code, and with the last digit it is whole and a green wave goes out over it. Taking a character back calls its leaves in. Until the number is whole it is not a code anyone can pay, and Share Code waits. The tree is read off what the code holds: one branch to each digit of the number, clockwise from the top, 0 the shortest and 9 the longest, and every letter of the name makes the whole tree wider and taller, so no two numbers have the same one. The code is the page's own two colours, black on white in light mode and white on black in dark, with the tree green. Share Code sits under it and sends StarHash's own version of the code: rounded dots, green-eyed corners and the StarHash mark in the middle. Profile puts everything down the middle: your photo (tap it to choose one from your library), your name large under it, typed in place, and your number.

## Choosing a recipient

The recipient screen opens with the keyboard up on its numbers, since most payments go to a merchant code typed on the spot. One field takes codes, numbers and names. From the top:

1. **Saved**: a contact or someone paid before whose number or code matches what you typed. Anything else shows as a **Number** or a **Merchant code**, paid as typed.
2. **Nearby**: codes and numbers you paid where you are standing (see [Nearby](#nearby)).
3. **Recent**: up to ten people and codes you paid last.
4. **Contacts**: matched letters are highlighted.

A number saved in your Contacts always shows under the name you saved it with, here, in Transactions and on Pay, ahead of the name a wallet's message gives. The total rides in a bar above the keyboard. A contact with several numbers asks which one, each shown with its carrier's logo, and a long press opens a contact's details with this year's total. Picking someone dials at once: the iPhone's call prompt, showing the whole code, is the approval. With Save transactions on, the payment is then saved as Pending, and dialling the same recipient and amount again within five minutes reuses it rather than adding a second.

Ten digits or more is a phone number (`+250 788 123 456` becomes `0788123456`); fewer is a MoMo Pay merchant code. Numbers starting 072 or 073 are Airtel, the rest MTN.

## Buy

Codes you dial often, each on a card with its symbol, name and code, and a call button beside it. Buy's codes are not logged in Transactions: the menu each one opens asks for the amount and your PIN itself.

- It comes with six: Pending approvals, Cash out, Airport parking, MTN Virtual Card, EVP Charging Card (`*581#`) and RRA Enoti (`*562#`).
- **+** adds your own: a name, a code that starts with `*` or `#` and ends with `#`, an optional note, and one of thirty symbols.
- Tap a card for its details (Edit, Dial, Delete). Hold it for Pin, Edit and Delete.
- Pin up to eight codes as tiles at the top, dialled in one tap. Rearrange in a pinned code's menu sets them wiggling so you can drag them into order.
- On iOS 27, swipe a card from the left to pin it or from the right to delete it.

Delete All Data brings back the six codes Buy comes with.

## Transactions

- **W M Y** picks This Week (the default, Monday to Sunday whatever the iPhone's region), This Month or This Year.
- A summary card shows what you spent, what came in and the fees, over a bar chart you can press and slide along.
- Payments are grouped by day, with a red arrow for money out and a green one for money in. Pending payments carry a yellow badge; failed ones are struck through and count towards nothing.
- Airtime, bundles, electricity, water and TV show as **Bought**, with what was bought as their symbol, rather than as money sent. Their wallet's message says so ("You have bought 1,000 RWF of airtime"), or the name they were paid to does.
- Search covers every payment, not just the period: names, numbers, codes, amounts and references.
- Hold a payment for Verify, Mark as Failed and Delete. On iOS 27, swipe left for a red trash, or all the way across to delete at once.

## Reports

A month at a time, stepping back through every month with payments in it: what went out, compared with the month before, what came in and the fees; a few sentences on what stands out, written on the iPhone (by Apple Intelligence on iOS 26 and later in a language it speaks, by StarHash itself otherwise); where the money went by category; who was paid the most; and the month's highlights (the biggest payment, the average a day, the busiest weekday, what was bought). The weekly and monthly summary notifications open it.

## Categories

Every payment can carry a category: Airtime, Bundles, Electricity, Water, TV, Restaurants, Groceries, Transport, Bills, Shopping, Health, Education, Family, Savings or Other. StarHash fills them in from the merchant's name and, with **Smart categories** on (Settings, Transactions), asks the on-device model about names its rules cannot place. Only the name is asked about; a category chosen by hand is never changed.

## Transaction details

A page of its own for each payment: who, how much, a category, the fee, date and time, the carrier's reference, the number or merchant code, the balance after, the status, a map of where you paid (with Nearby on) and what you sent them this year.

Its actions are Pay Again (Send Money for money you received), Verify, Mark as Failed and Delete. Verify settles a payment with its wallet's message, pasted in ([Auto-verify](auto-verify.md#verify-a-payment-by-hand)). A payment that did not go through can be marked failed; it stays, struck through, and can still be verified later.

Deletes ask first, except a swipe, unless you turn that off, in Settings or with Don't Ask Again on the question itself.

## Nearby

Off until you turn it on, and it needs precise location.

- Location is read only while you pay, from the moment the recipient screen opens, and never holds up the dial.
- A payment keeps where it was made only when it goes to a merchant code or to a number that is not in your Contacts. Paying a contact never records where you were.
- Suggestions need a fix accurate to 50 m, both now and when the payment was made, and a payment within 40 m of you, or within the two fixes' combined accuracy when that is wider (up to 100 m). Up to three show, nearest first, before you start typing.
- A merchant shows under the name its code is registered under, from its confirmation SMS, which can differ from the shop's sign.
- No place is ever named or looked up. Deleting a payment forgets its place, and turning Nearby off erases them all.

## Settings

| Card | What's in it |
| --- | --- |
| Profile | Your name and number, and your QR code |
| Transactions | Save transactions, Auto-verify transactions, Ask before deleting, Smart categories, Notifications |
| Recipients | Enable contacts, Nearby, Save recent recipients |
| Pay & Buy | Default page: Pay or Buy |
| Display | Appearance: System, Dark or Light; Language, English or Kinyarwanda, in the Settings app |
| Security | Face ID (Touch ID, or Passcode Lock on an iPhone without either), Scam warnings |
| Your Data | Export data, Import data |
| More | Terms of Service, Privacy Policy, Request a Feature, Support on Ko-fi, About StarHash |

- The lock is off until you turn it on, and asks before it turns on or off. It asks as StarHash opens and after more than a minute away, so a payment's trip to the call screen does not trigger it, and it hides StarHash in the app switcher.
- **Support on Ko-fi** opens [Shima's Ko-fi page](https://ko-fi.com/devbyshima) in the browser, for anyone who wants to give something back. StarHash stays free either way.
- **About StarHash** holds What's New, Replay Onboarding, the developer's note (with Write to Shima and Buy Shima a coffee under it) and a link to the source code.
- **Export data** saves everything StarHash keeps (payments, Buy's codes and your profile) as one JSON file, wherever you choose. **Import data** adds what is in such a file and not already here, changing nothing that is.
- **Scam warnings** holds back a message that looks like your wallet's but came from someone's own number, or asks for money back, and warns you instead of logging it ([Auto-verify](auto-verify.md#scam-warnings)).
- **Delete All Data** erases everything StarHash keeps (payments, Buy's codes, your wallet and settings) and starts again from onboarding, like deleting an account.
- The footer shows the version and the build, for example `1.0.0 (1)`.

## Shortcuts, Siri and links

| Action | What it does |
| --- | --- |
| Pay with StarHash | Opens the Pay keypad |
| Check Wallet Balance | Dials your wallet's balance code |
| Process Carrier SMS | With Auto-verify on, logs or confirms an MTN MoMo or Airtel Money message, without opening the app |

Siri knows phrases such as "Pay with StarHash" and "Check my balance in StarHash".

The `starhash://` scheme opens `pay`, `buy`, `activity`, `settings`, `transaction/<id>` or `scan` (the scanner). `starhash://pay?to=<number or code>&name=<name>&amount=<n>` is a StarHash QR code's link and chooses who to pay.

## Widgets

- **Buy**, small and medium, on the page's colour, pale grey or black, pinned codes first. The small widget is your first code, its symbol and name. The medium one is four tiles, each a code's symbol, name and code; with more codes than fit, the last tile is More, which pages through them right on the widget. A tap dials the code through the iPhone's call prompt.
- **Scan to Pay**: a small widget, its symbol and its name, and a Control Center and Lock Screen control, both opening the scanner.

The widgets read your data through an App Group, which needs a paid developer team ([Development](development.md#widgets-and-the-app-group)); without one they show StarHash's own codes.

## Look and feel

- A `#F2F3F6` page with white cards in light mode, black `#000000` with `#171717` cards in dark, and the green `#00D957` as the accent and the brand: the buttons (with near-black words), switches, the chart, the selected tab, the empty-state drawings, the app icon and the launch. Money in and confirmed payments are green too; yellow `#F2BB07` marks pending payments and red `#F36209` money out, failed payments and deletes.
- StarHash's own icons throughout, one soft and rounded set drawn for the app. Settings' rows each carry one in green; tap a row's icon to read what it does, and again to hide it.
- English and Kinyarwanda, chosen per app in the Settings app.
- [Space Grotesk](https://github.com/floriankarsten/space-grotesk) throughout, following Dynamic Type.
- Cards and lists are flat. Liquid Glass, on iOS 26 and later (materials on iOS 18), is for what floats over the page: the tab bar, the header buttons, sheets and Buy's call buttons.
- Hand-drawn doodles for every empty state, and haptics on every press.
