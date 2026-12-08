/// Getting records off the phone and onto the owner's: the secondary-sales
/// CSV, the end-of-day text for the owner, and the day file a salesman's
/// phone hands to the owner's phone to be merged.
///
/// Nothing here sends anything; the UI copies the text to the clipboard and
/// the salesman pastes it into his own chat app.
library;

import 'dart:convert';

import 'book.dart';
import 'metrics.dart';
import 'money.dart';
import 'route.dart';

/// Quotes a CSV field when it needs it (RFC 4180), and defuses a leading
/// `= + - @` so a spreadsheet does not run a shop name as a formula.
String csvField(String s) {
  var v = s;
  if (v.isNotEmpty && '=+-@'.contains(v[0])) v = "'$v";
  if (v.contains(RegExp('[",\r\n]'))) return '"${v.replaceAll('"', '""')}"';
  return v;
}

const List<String> ordersCsvHeader = [
  'date',
  'salesman',
  'beat',
  'outlet',
  'outlet_tax_id',
  'product_code',
  'product',
  'qty',
  'rate',
  'taxable_value',
  'tax_rate_pct',
  'tax',
  'total',
];

/// One row per order line over [days] — the secondary-sales register a
/// principal or an accountant asks for. Amounts in major units, two decimals.
String ordersCsv(Book book, List<DateTime> days) {
  final keys = {for (final d in days) dayKey(d)};
  final products = book.productById;
  final outlets = book.outletById;
  final beats = book.beatById;
  final salesmen = book.salesmanById;
  final visits =
      book.visits.where((v) => keys.contains(v.day) && v.isProductive).toList()
        ..sort((a, b) {
          final c = a.day.compareTo(b.day);
          return c != 0 ? c : a.at.compareTo(b.at);
        });
  final rows = <List<String>>[ordersCsvHeader];
  for (final v in visits) {
    final o = outlets[v.outletId];
    for (final l in v.lines) {
      final p = products[l.productId];
      rows.add([
        v.day,
        salesmen[v.salesmanId]?.name ?? v.salesmanId,
        o == null ? '' : (beats[o.beatId]?.name ?? ''),
        o?.name ?? v.outletId,
        o?.taxId ?? '',
        p?.code ?? '',
        p?.name ?? l.productId,
        '${l.qty}',
        plainAmount(l.priceMinor),
        plainAmount(l.valueMinor),
        formatRateBp(l.taxBp).replaceAll('%', ''),
        plainAmount(l.taxMinor),
        plainAmount(l.valueMinor + l.taxMinor),
      ]);
    }
  }
  return '${rows.map((r) => r.map(csvField).join(',')).join('\r\n')}\r\n';
}

/// The end-of-day message a salesman sends his owner.
String daySummaryText(Book book, String salesmanId, DateTime day) {
  final c = book.currency;
  final name = book.salesmanById[salesmanId]?.name ?? 'Salesman';
  final route = dayRoute(book, salesmanId, day);
  final p = productivityFor(book, salesmanId, [day]);
  final b = StringBuffer()
    ..writeln('$name — beat report ${dayKey(day)}')
    ..writeln(
      'Calls ${p.calls}/${p.scheduled} scheduled · coverage ${p.coverage}',
    )
    ..writeln('Productive ${p.productive} · strike rate ${p.strikeRate}')
    ..writeln('Lines ${p.lines} · LPC ${p.linesPerCall} · units ${p.units}')
    ..writeln(
      'Order value ${formatMoney(p.valueMinor, c)} + tax '
      '${formatMoney(p.taxMinor, c)}',
    );
  final missed = route.where((s) => s.status == StopStatus.pending).toList();
  if (missed.isNotEmpty) {
    b.writeln('Not visited: ${missed.map((s) => s.outlet.name).join(', ')}');
  }
  final closed = route.where((s) => s.status == StopStatus.closed).toList();
  if (closed.isNotEmpty) {
    b.writeln('Closed: ${closed.map((s) => s.outlet.name).join(', ')}');
  }
  return b.toString().trimRight();
}

/// The visits one salesman recorded on one day, as a self-describing JSON
/// document. Paste it into the owner's phone with "Import a day".
String dayFile(Book book, String salesmanId, DateTime day) {
  final key = dayKey(day);
  return jsonEncode({
    'format': 'beatbook-day',
    'version': 1,
    'salesmanId': salesmanId,
    'day': key,
    'visits': [
      for (final v in book.visits)
        if (v.salesmanId == salesmanId && v.day == key) v.toJson(),
    ],
  });
}

class MergeResult {
  const MergeResult({
    required this.book,
    required this.added,
    required this.replaced,
    required this.unchanged,
    required this.skipped,
  });

  final Book book;

  /// Visits new to this phone.
  final int added;

  /// Visits that replaced an older copy of the same shop-day.
  final int replaced;

  /// Incoming visits ignored because this phone already holds the same or a
  /// newer copy.
  final int unchanged;

  /// Incoming visits for shops, salesmen or products this phone does not
  /// know — set the phones up from the same book first.
  final int skipped;

  String get summary =>
      '$added added, $replaced updated, $unchanged already up to date, '
      '$skipped skipped';
}

/// Merges a pasted [dayFile] into [book]. Safe to run twice: the same file a
/// second time changes nothing. For each shop-day the copy recorded later
/// wins. Throws [FormatException] if the text is not a day file.
MergeResult mergeDayFile(Book book, String text) {
  Object? json;
  try {
    json = jsonDecode(text.trim());
  } on FormatException {
    throw const FormatException('That is not a BeatBook day file');
  }
  if (json is! Map || json['format'] != 'beatbook-day') {
    throw const FormatException('That is not a BeatBook day file');
  }
  if (json['version'] != 1) {
    throw const FormatException('Unsupported day-file version');
  }
  final List<Visit> incoming;
  try {
    incoming = [
      for (final v in (json['visits'] as List? ?? const []))
        Visit.fromJson((v as Map).cast<String, Object?>()),
    ];
  } on TypeError {
    throw const FormatException('The day file is damaged');
  }

  final outlets = book.outletById;
  final salesmen = book.salesmanById;
  final products = book.productById;
  var next = book;
  var added = 0, replaced = 0, unchanged = 0, skipped = 0;
  for (final v in incoming) {
    final known =
        outlets.containsKey(v.outletId) &&
        salesmen.containsKey(v.salesmanId) &&
        v.lines.every((l) => products.containsKey(l.productId));
    if (!known) {
      skipped++;
      continue;
    }
    final here = next.visitAt(v.outletId, v.day);
    if (here == null) {
      added++;
    } else if (!v.at.isAfter(here.at)) {
      unchanged++;
      continue;
    } else {
      replaced++;
    }
    next = next.withVisit(v);
  }
  return MergeResult(
    book: next,
    added: added,
    replaced: replaced,
    unchanged: unchanged,
    skipped: skipped,
  );
}
