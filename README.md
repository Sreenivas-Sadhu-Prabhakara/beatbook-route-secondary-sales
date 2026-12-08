# BeatBook — beat route and secondary-sales app for FMCG distributors

The beat salesman's paper book, on his phone: today's shops in walking order, a shelf count
and an order at each one, and the numbers the owner asks for — calls, productive calls, lines
sold, and what sold where. Offline, on-device, no account.

Explainer site: **<https://sreenivas-sadhu-prabhakara.github.io/beatbook-route-secondary-sales/>** ·
part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/).

## What it does

- **Today's route, in order.** Every beat assigned to the salesman for that weekday, shop by
  shop in walking order. The next shop to visit is at the top; each shop is marked ordered,
  no order, closed or to visit. A shop visited off the route is kept and flagged off-route.
- **Per-store order form.** All active products with price and case size. Price and tax rate
  are copied onto the order when it is taken, so a later price change never rewrites history.
  Running lines, units, value and tax at the bottom.
- **In-store stock check with a suggested order.** Count the shelf. The app takes the last
  count and last order at that shop and works out
  `sold = last count + last order − today's count` and
  `suggested = sold − today's count`, rounded up to whole cases — enough to start the next
  beat cycle holding one cycle of sales. The working is shown; the salesman decides.
- **Productivity rolled up for the owner.** Per salesman and in total, for today, the last
  7 days or this month: scheduled calls, calls, coverage, productive calls, strike rate,
  lines sold, lines per call, order value, tax and drop size.
- **Secondary sales by product.** Units, value, tax and number of shops buying each product,
  and a CSV register with one row per order line (date, salesman, beat, outlet, outlet
  GSTIN/TIN, product, qty, rate, taxable value, tax rate, tax, total) for GST sales records
  and secondary-sales reports to principals.
- **Phone to phone, without a server.** The owner copies the set-up book to each salesman's
  phone. At day end the salesman copies a day report (plain text) and a day file (JSON) and
  sends them from his own chat app. The owner pastes the day file into *Import a day*: it
  merges idempotently, the later copy of a shop-day wins, and visits for shops or products the
  owner's book doesn't know are skipped and counted.

## Who it's for

Small FMCG distributors, sub-stockists and super-stockists in India and the Philippines with
2–20 field salesmen on fixed beats to kirana shops and sari-sari stores, currently running on
a paper beat-book and WhatsApp.

## The named rules it implements

There is no regulation that governs a beat book. The rules here are the field-sales
conventions FMCG principals and distributors use, and the record-keeping the catalog entry
asks for:

| Rule | What the app does | Where |
| --- | --- | --- |
| Coverage = scheduled shops visited ÷ scheduled calls | Scheduled calls come from beats × weekdays | `lib/domain/metrics.dart` |
| Productive call = a call with an order of ≥ 1 line; strike rate = productive ÷ calls | | `lib/domain/metrics.dart` |
| Lines sold; lines per call (LPC) = lines ÷ productive calls; drop size = value ÷ productive calls | One product on one order = one line | `lib/domain/metrics.dart` |
| Norm-based suggested order from shelf count | `sold = last count + last order − now`; order `sold − now`, up to whole cases | `lib/domain/route.dart` |
| GST / VAT on each order line | Rate **entered by the user per product — check current rules**; integer half-up rounding per line | `lib/domain/money.dart` |
| Secondary-sales register | One CSV row per order line, with the outlet's GSTIN/TIN | `lib/domain/exchange.dart` |

Amounts are integer minor units (paise, centavos); tax rates are integer basis points; ratios
are computed in integers. No floating point touches money.

## Install and run

Flutter 3.44 or newer with Dart 3.12.

```sh
flutter pub get
flutter run                 # on a connected phone or emulator

flutter test                # route, stock-check, metrics, CSV and merge rules + widget tests
flutter analyze

flutter build apk --release # Android
flutter build ios --release # iOS, on a Mac with Xcode
```

Setup order on a new phone: **Setup** tab → distributor name and currency (₹ / ₱) → add
salesmen → add products (price before tax, tax %, units per case) → add beats (salesman and
weekdays) → add shops to each beat and arrange the walking order with the arrows.
*Copy whole book* and send it to each salesman, who uses *Restore a book*.

### Layout

```
lib/
  domain/   pure Dart rules, no Flutter imports (a test enforces it)
    book.dart       products, salesmen, beats, outlets, visits; JSON; buildVisit rules
    route.dart      the day's ordered route, next stop, suggested order
    metrics.dart    productivity and secondary-sales rollups
    exchange.dart   orders CSV, day report text, day file + merge
    money.dart      minor units, ₹/₱ formatting, tax in basis points
  data/     one JSON document in shared_preferences
  ui/       Today · Owner · Setup tabs, the visit screen
test/       unit tests per domain rule, widget tests of the beat walk
docs/       the explainer site published with GitHub Pages
```

One dependency beyond Flutter: `shared_preferences`, the smallest local store that works on
Android and iOS. Copying between phones uses the system clipboard; nothing is sent by the app.

## Scope and accuracy

What it does **not** do:

- **No server, no live sync, no automatic backup.** The owner sees a salesman's day only when
  the day file is sent and imported. Copy the whole book now and then as a backup.
- **Master data must match.** Day files merge only into a book that has the same shops,
  salesmen and products (ids) — set every phone up from the owner's book. Unknown records are
  skipped and counted, never guessed.
- **Not an invoicing or tax tool.** It raises no GST/VAT invoice and knows no tax rates; the
  tax shown is per line at the rate you entered, a guide for your billing software. Your
  invoice may round per invoice instead of per line.
- **The suggested order assumes** the last order was delivered in full and that the shop buys
  the product only from you. It needs an earlier counted visit to that shop; otherwise there
  is no suggestion.
- **Not covered:** distributor warehouse stock, deliveries and returns, schemes and discounts,
  retailer credit and collections, GPS proof of visit, targets and incentives, maps.
- **One visit per shop per day.** Recording the same shop again that day replaces the earlier
  visit (the later one wins, also when merging).
- **Rollup periods** are today, last 7 days and this month on the device's calendar. Shops
  scheduled are computed from the *current* beat set-up, so editing a beat changes past
  coverage figures.
- English interface only.

Decisions made while building (no product owner was available to ask): beats are ordered by
name when a salesman has several on one day; a closed shop counts as a call but not a
productive one; lines per call divides by productive calls, not all calls; off-route visits
count as calls but not toward coverage.

MIT licensed.
