/// Money for the order form and the rollups.
///
/// Every amount is an `int` of **minor units** — paise for rupees, centavos for
/// pesos — so a month of order lines adds up exactly. Tax rates are `int`
/// basis points (1800 = 18.00%).
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

enum Currency {
  inr('INR', '₹', indianGrouping: true),
  php('PHP', '₱', indianGrouping: false);

  const Currency(this.code, this.symbol, {required this.indianGrouping});

  final String code;
  final String symbol;

  /// `12,34,567` for rupees, `1,234,567` for pesos.
  final bool indianGrouping;

  static Currency fromCode(Object? code) => Currency.values.firstWhere(
    (c) => c.code == code,
    orElse: () => Currency.inr,
  );
}

/// The largest amount the app accepts in one field: 10 crore / 100 million in
/// major units. Anything above is a typing slip, not a beat order.
const int maxAmountMinor = 100000000 * 100;

/// Groups a run of digits by the currency's convention.
String groupDigits(String digits, {required bool indian}) {
  if (digits.length <= 3) return digits;
  String groupFromRight(String s, int size) {
    final out = <String>[];
    var end = s.length;
    while (end > 0) {
      final start = end - size < 0 ? 0 : end - size;
      out.insert(0, s.substring(start, end));
      end = start;
    }
    return out.join(',');
  }

  if (!indian) return groupFromRight(digits, 3);
  final last3 = digits.substring(digits.length - 3);
  return '${groupFromRight(digits.substring(0, digits.length - 3), 2)},$last3';
}

/// `₹1,23,456.50`, `₱1,234`. Whole amounts drop the `.00`.
String formatMoney(int minor, Currency currency) {
  final negative = minor < 0;
  final abs = minor.abs();
  final major = groupDigits(
    (abs ~/ 100).toString(),
    indian: currency.indianGrouping,
  );
  final cents = abs % 100;
  final tail = cents == 0 ? '' : '.${cents.toString().padLeft(2, '0')}';
  return '${negative ? '-' : ''}${currency.symbol}$major$tail';
}

/// Plain `1234.50` for CSV: no symbol, no grouping, always two decimals.
String plainAmount(int minor) {
  final sign = minor < 0 ? '-' : '';
  final abs = minor.abs();
  return '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
}

/// Reads a typed price like `24`, `24.5`, `1,250.75`, `₹24` into minor units.
/// Returns null for anything that is not one non-negative amount with at most
/// two decimals, or that is above [maxAmountMinor].
int? parseMoney(String text) {
  var s = text.trim().replaceAll(',', '').replaceAll(' ', '');
  for (final c in Currency.values) {
    s = s.replaceAll(c.symbol, '');
  }
  final m = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(s);
  if (m == null) return null;
  final major = int.tryParse(m.group(1)!);
  if (major == null || m.group(1)!.length > 12) return null;
  final frac = (m.group(2) ?? '').padRight(2, '0');
  final minor = major * 100 + int.parse(frac);
  return minor > maxAmountMinor ? null : minor;
}

/// Reads a rate like `18`, `12.5`, `5%` into basis points (1800, 1250, 500).
/// Null unless 0–100% with at most two decimals.
int? parseRateBp(String text) {
  final s = text.trim().replaceAll('%', '').trim();
  final m = RegExp(r'^(\d{1,3})(?:\.(\d{1,2}))?$').firstMatch(s);
  if (m == null) return null;
  final bp =
      int.parse(m.group(1)!) * 100 +
      int.parse((m.group(2) ?? '').padRight(2, '0'));
  return bp > 10000 ? null : bp;
}

/// `1800` → `18%`, `1250` → `12.5%`.
String formatRateBp(int bp) {
  final whole = bp ~/ 100;
  final frac = bp % 100;
  if (frac == 0) return '$whole%';
  final f = frac % 10 == 0 ? '${frac ~/ 10}' : frac.toString().padLeft(2, '0');
  return '$whole.$f%';
}

/// Tax on [amountMinor] at [rateBp], rounded half-up to the minor unit.
///
/// Integer only: `amount × bp / 10000`, with the half added before the
/// division. Used per order line; the invoice your billing software raises may
/// round per invoice instead, so a total here can differ by a paisa per line.
int taxOn(int amountMinor, int rateBp) {
  assert(amountMinor >= 0 && rateBp >= 0);
  return (amountMinor * rateBp + 5000) ~/ 10000;
}
