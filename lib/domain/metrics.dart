/// Field-sales productivity and secondary sales, rolled up for the owner.
///
/// Terms, as FMCG distributors use them (conventions, not regulation):
///
/// - **Scheduled calls** — shops on the salesman's beats for the days counted.
/// - **Calls** — shops he recorded a visit at, on route or off.
/// - **Coverage** — scheduled shops that got a visit ÷ scheduled calls.
/// - **Productive calls** — calls where an order with at least one line was
///   taken. **Strike rate** = productive ÷ calls.
/// - **Lines sold** — order lines across productive calls (one product on one
///   order = one line). **Lines per call (LPC)** = lines ÷ productive calls.
library;

import 'book.dart';
import 'route.dart';

/// Every day from [from] to [to] inclusive. Empty if [to] is before [from].
/// Capped at 366 days: a rollup longer than a year is a typing slip.
List<DateTime> daysBetween(DateTime from, DateTime to) {
  final out = <DateTime>[];
  var d = DateTime(from.year, from.month, from.day);
  final end = DateTime(to.year, to.month, to.day);
  while (!d.isAfter(end) && out.length < 366) {
    out.add(d);
    d = DateTime(d.year, d.month, d.day + 1);
  }
  return out;
}

class Productivity {
  const Productivity({
    required this.scheduled,
    required this.covered,
    required this.calls,
    required this.productive,
    required this.lines,
    required this.units,
    required this.valueMinor,
    required this.taxMinor,
  });

  static const Productivity zero = Productivity(
    scheduled: 0,
    covered: 0,
    calls: 0,
    productive: 0,
    lines: 0,
    units: 0,
    valueMinor: 0,
    taxMinor: 0,
  );

  final int scheduled;
  final int covered;
  final int calls;
  final int productive;
  final int lines;
  final int units;

  /// Order value before tax.
  final int valueMinor;
  final int taxMinor;

  int get offRouteCalls => calls - covered;

  Productivity operator +(Productivity o) => Productivity(
    scheduled: scheduled + o.scheduled,
    covered: covered + o.covered,
    calls: calls + o.calls,
    productive: productive + o.productive,
    lines: lines + o.lines,
    units: units + o.units,
    valueMinor: valueMinor + o.valueMinor,
    taxMinor: taxMinor + o.taxMinor,
  );

  String get coverage => percent(covered, scheduled);
  String get strikeRate => percent(productive, calls);
  String get linesPerCall => ratio1(lines, productive);

  /// Average order value per productive call, before tax, in minor units.
  int get dropSizeMinor => productive == 0 ? 0 : valueMinor ~/ productive;
}

/// `n ÷ d` as a percentage with one decimal, rounded half-up, in integers.
/// `—` when there is nothing to divide by.
String percent(int n, int d) => d == 0 ? '—' : '${ratio1(n * 100, d)}%';

/// `n ÷ d` with one decimal, rounded half-up. `—` when [d] is zero.
String ratio1(int n, int d) {
  if (d == 0) return '—';
  final tenths = (n * 20 + d) ~/ (2 * d);
  return '${tenths ~/ 10}.${tenths % 10}';
}

Productivity _fromVisits(Iterable<Visit> visits) {
  var p = Productivity.zero;
  for (final v in visits) {
    p =
        p +
        Productivity(
          scheduled: 0,
          covered: 0,
          calls: 1,
          productive: v.isProductive ? 1 : 0,
          lines: v.isProductive ? v.lines.length : 0,
          units: v.units,
          valueMinor: v.valueMinor,
          taxMinor: v.taxMinor,
        );
  }
  return p;
}

/// One salesman over the given days.
Productivity productivityFor(
  Book book,
  String salesmanId,
  List<DateTime> days,
) {
  var scheduled = 0;
  var covered = 0;
  final keys = <String>{};
  for (final day in days) {
    keys.add(dayKey(day));
    for (final s in dayRoute(book, salesmanId, day)) {
      if (s.offRoute) continue;
      scheduled++;
      if (s.visit != null) covered++;
    }
  }
  final v = _fromVisits(
    book.visits.where(
      (v) => v.salesmanId == salesmanId && keys.contains(v.day),
    ),
  );
  return Productivity(
    scheduled: scheduled,
    covered: covered,
    calls: v.calls,
    productive: v.productive,
    lines: v.lines,
    units: v.units,
    valueMinor: v.valueMinor,
    taxMinor: v.taxMinor,
  );
}

class SalesmanRow {
  const SalesmanRow(this.salesman, this.p);
  final Salesman salesman;
  final Productivity p;
}

/// The owner's table: one row per salesman, plus the distributor total.
({List<SalesmanRow> rows, Productivity total}) rollup(
  Book book,
  List<DateTime> days,
) {
  final rows = [
    for (final s in book.salesmen)
      SalesmanRow(s, productivityFor(book, s.id, days)),
  ];
  return (rows: rows, total: rows.fold(Productivity.zero, (t, r) => t + r.p));
}

class SkuSales {
  const SkuSales({
    required this.productId,
    required this.name,
    required this.code,
    required this.units,
    required this.valueMinor,
    required this.taxMinor,
    required this.outlets,
  });

  final String productId;
  final String name;
  final String code;
  final int units;
  final int valueMinor;
  final int taxMinor;

  /// Distinct shops that bought it — the "numeric distribution" a principal
  /// asks about.
  final int outlets;
}

/// Secondary sales by product over [days], biggest value first. Products no
/// longer in the catalogue still appear, under their stored id.
List<SkuSales> skuSales(Book book, List<DateTime> days, {String? salesmanId}) {
  final keys = {for (final d in days) dayKey(d)};
  final units = <String, int>{};
  final value = <String, int>{};
  final tax = <String, int>{};
  final shops = <String, Set<String>>{};
  for (final v in book.visits) {
    if (!keys.contains(v.day) || !v.isProductive) continue;
    if (salesmanId != null && v.salesmanId != salesmanId) continue;
    for (final l in v.lines) {
      units[l.productId] = (units[l.productId] ?? 0) + l.qty;
      value[l.productId] = (value[l.productId] ?? 0) + l.valueMinor;
      tax[l.productId] = (tax[l.productId] ?? 0) + l.taxMinor;
      (shops[l.productId] ??= {}).add(v.outletId);
    }
  }
  final products = book.productById;
  final out = [
    for (final id in units.keys)
      SkuSales(
        productId: id,
        name: products[id]?.name ?? id,
        code: products[id]?.code ?? '',
        units: units[id]!,
        valueMinor: value[id]!,
        taxMinor: tax[id]!,
        outlets: shops[id]!.length,
      ),
  ];
  out.sort((a, b) {
    final c = b.valueMinor.compareTo(a.valueMinor);
    return c != 0 ? c : a.name.compareTo(b.name);
  });
  return out;
}
