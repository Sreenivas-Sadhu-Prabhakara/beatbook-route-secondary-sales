import 'package:beatbook/domain/book.dart';
import 'package:beatbook/domain/metrics.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  test('ratios are rounded half-up to one decimal, in integers', () {
    expect(ratio1(3, 2), '1.5');
    expect(ratio1(1, 3), '0.3');
    expect(ratio1(2, 3), '0.7');
    expect(ratio1(0, 5), '0.0');
    expect(ratio1(1, 0), '—');
    expect(percent(1, 3), '33.3%');
    expect(percent(2, 3), '66.7%');
    expect(percent(3, 4), '75.0%');
    expect(percent(0, 0), '—');
  });

  test('daysBetween is inclusive and crosses month ends', () {
    final d = daysBetween(DateTime(2026, 11, 29), DateTime(2026, 12, 2));
    expect(d.map(dayKey), [
      '2026-11-29',
      '2026-11-30',
      '2026-12-01',
      '2026-12-02',
    ]);
    expect(daysBetween(tuesday, monday), isEmpty);
    expect(daysBetween(DateTime(2020), DateTime(2030)), hasLength(366));
  });

  test('one salesman, one day', () {
    final p = productivityFor(ravisMonday(), 's-ravi', [monday]);
    expect(p.scheduled, 4);
    expect(p.covered, 3);
    expect(p.calls, 4);
    expect(p.offRouteCalls, 1);
    expect(p.productive, 2);
    expect(p.lines, 3);
    expect(p.units, 28);
    expect(p.valueMinor, 12 * 3250 + 6 * 11000 + 10 * 1000);
    expect(p.taxMinor, 7020 + 3300);
    expect(p.coverage, '75.0%');
    expect(p.strikeRate, '50.0%');
    expect(p.linesPerCall, '1.5');
    expect(p.dropSizeMinor, 57500);
  });

  test('scheduled calls add up over a week of beat days', () {
    final week = daysBetween(monday, monday.add(const Duration(days: 6)));
    // Mon: Bus Stand + Market Road (4), Thu: Market Road (3).
    expect(productivityFor(fixtureBook(), 's-ravi', week).scheduled, 7);
    expect(productivityFor(fixtureBook(), 's-anil', week).scheduled, 1);
  });

  test('the owner rollup totals every salesman', () {
    final r = rollup(ravisMonday(), [monday]);
    expect(r.rows.map((x) => x.salesman.name), ['Ravi', 'Anil']);
    expect(r.rows[1].p.calls, 0);
    expect(r.rows[1].p.strikeRate, '—');
    expect(r.total.calls, 4);
    expect(r.total.valueMinor, 115000);
  });

  test('secondary sales by product, biggest first', () {
    final b = ravisMonday().withVisit(
      visit('v5', 'o3', 's-ravi', monday, order: {'p-soap': 24}),
    );
    final s = skuSales(b, [monday]);
    expect(s.map((x) => x.productId), ['p-soap', 'p-tea', 'p-bis']);
    expect(s.first.units, 36);
    expect(s.first.valueMinor, 36 * 3250);
    expect(s.first.outlets, 2);
    expect(s.first.code, 'SP100');
    expect(skuSales(b, [tuesday]), isEmpty);
    expect(skuSales(b, [monday], salesmanId: 's-anil'), isEmpty);
  });
}
