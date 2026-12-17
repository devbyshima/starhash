# Codes and fees

StarHash dials USSD codes on your behalf. This page lists every code it builds, how it reads what you type, and how fees are worked out.

## Payment codes

MTN MoMo and Airtel Money share the `*182#` menu, so the codes are the same from either wallet. Only which network counts as "other" changes.

| What | Code |
| --- | --- |
| Send to a number on your wallet's network | `*182*1*1*NUMBER*AMOUNT#` |
| Send to a number on the other network | `*182*1*2*NUMBER*AMOUNT#` |
| Pay a merchant code | `*182*8*1*CODE*AMOUNT#` |
| Check your balance, MTN MoMo | `*182*6*1#` |
| Check your balance, Airtel Money | `*182#` (the menu: no balance shortcut has been confirmed) |

The code is opened as a `tel:` link, with each `#` sent as `%23`.

> [!WARNING]
> The Airtel codes follow Airtel Rwanda's Airtel Money customer service charter (`*182#`, and `*182*8*1#` for merchants) and its note that `*182*1*2#` sends between Airtel Money and MTN MoMo. They still need a check on a real Airtel SIM.

## How what you type is read

- Ten digits or more is a phone number. `+250 788 123 456` and `00250788123456` both become `0788123456`.
- Fewer than ten digits is a MoMo Pay merchant code.
- Numbers starting 072 or 073 are Airtel; 078 and 079 are MTN.
- A number on the other network from your wallet is sent with `*182*1*2*`.
- Amounts are whole francs, from 1 to 10,000,000 RWF.

StarHash only dials a recipient it can pay: a sender whose number is masked in an SMS, for example, has nothing to dial.

## Buy's codes

Buy comes with six codes. Each opens a menu on the network, which asks for anything it needs (an amount, your PIN), so Buy's dials are not logged in Transactions.

| Code | What it does |
| --- | --- |
| `*182*7*1#` | Pending approvals: payments waiting for your PIN, such as a shop's or Irembo's request |
| `*182*7*2#` | Cash out: start a withdrawal, which MTN asks for before an agent's prompt |
| `*182*3*8#` | Airport parking: pay a Kigali airport parking ticket |
| `*182*2*6#` | MTN Virtual Card: top up, offload or see MoMo's virtual card |
| `*581#` | EVP Charging Card |
| `*562#` | RRA Enoti |

The `*182#` codes are MTN's, shown whichever wallet you use. A list saved before a default was added gets it once, at the end; one you delete stays deleted. You can add your own: a code must start with `*` or `#`, end with `#`, and hold only digits, `*` and `#`.

## Fees

Pay shows no fee, except when it offers to split a payment (below). Fees appear in Transactions once a payment is confirmed:

- **Confirmed by SMS**: the fee is the one in your wallet's message.
- **Confirmed by hand**: the fee is worked out from the carriers' published prices, for the wallet the payment was dialled with.

A pending payment has no fee yet, and marking a payment failed clears it.

### Splitting large payments

MTN charges 250 to send up to 150,000 and 1,500 from 150,001, so a large payment can cost less sent as several smaller ones. With **Split large payments** on (Settings, Pay & Buy; off until you turn it on, and only with auto-verify on, since each part is confirmed by its own SMS), Pay offers to do that whenever it saves something:

| Amount (RWF) | Parts | Fees in parts | As one payment | Saved |
| --- | --- | --- | --- | --- |
| 150,001 to 300,000 | 2 | 500 | 1,500 | 1,000 |
| 300,001 to 450,000 | 3 | 750 | 1,500 | 750 |
| 450,001 to 600,000 | 4 | 1,000 | 1,500 | 500 |
| 600,001 to 750,000 | 5 | 1,250 | 1,500 | 250 |

The parts are 150,000 each and then what is left, so 400,000 goes as 150,000, 150,000 and 100,000. Larger amounts save too from 2,000,001 to 2,600,000 and from 5,000,001 to 7,160,000, as one part at the top of a band and the rest (2,300,000 goes as 2,000,000, 150,000 and 150,000, for 2,000 rather than 3,000). StarHash takes the cheapest plan, and fewer parts when two cost the same. Only MTN MoMo to MTN MoMo is split: payments to the other network, Airtel Money to Airtel Money and merchant codes cost the same or nothing whatever the amount. A plan never has more than five parts, since each is a PIN to type.

Each part is dialled on its own from the parts' sheet and is its own transaction, confirmed by its own SMS. Dialling a part again after a cancelled call keeps it one payment.

### Published prices used (checked 4 October 2026)

**MTN MoMo to MTN MoMo**

| Amount (RWF) | Fee (RWF) |
| --- | --- |
| 1 to 1,000 | 20 |
| 1,001 to 10,000 | 100 |
| 10,001 to 150,000 | 250 |
| 150,001 to 2,000,000 | 1,500 |
| 2,000,001 to 5,000,000 | 3,000 |
| 5,000,001 to 10,000,000 | 5,000 |

**Everything else**

| Payment | Fee (RWF) |
| --- | --- |
| To the other network | 20: transfers between providers run over eKash since 14 July 2026, capped at 20 |
| Airtel Money to Airtel Money | 0: Airtel Rwanda made sending free in June 2021 |
| To a merchant code | 0 for the payer |
| Money received | 0 |

The sources are listed in `Packages/StarHashKit/Sources/StarHashKit/Tariff.swift`. If a carrier changes its prices, a payment confirmed by SMS still shows the right fee; only payments confirmed by hand use these tables.
