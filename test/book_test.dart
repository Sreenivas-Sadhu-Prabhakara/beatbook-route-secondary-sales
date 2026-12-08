import 'dart:convert';

import 'package:beatbook/domain/book.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  test('day keys round-trip and reject impossible dates', () {
    expect(dayKey(DateTime(2026, 1, 5)), '2026-01-05');
    expect(parseDayKey('2026-12-08'), DateTime(2026, 12, 8));
    expect(parseDayKey('2026-02-30'), isNull);
    expect(parseDayKey('8/12/2026'), isNull);
  });

  test('new outlets go to the end of their beat', () {
    final b = fixtureBook();
    expect(b.outletsOn('b-mkt').map((o) => o.id), ['o1', 'o2', 'o3']);
    expect(b.outletsOn('b-mkt').map((o) => o.seq), [1, 2, 3]);
  });

  test('moving an outlet renumbers the walk and stops at the ends', () {
    var b = fixtureBook().moveOutlet('o3', -1);
    expect(b.outletsOn('b-mkt').map((o) => o.id), ['o1', 'o3', 'o2']);
    expect(b.outletsOn('b-mkt').map((o) => o.seq), [1, 2, 3]);
    b = b.moveOutlet('o1', -1);
    expect(b.outletsOn('b-mkt').map((o) => o.id), ['o1', 'o3', 'o2']);
  });

  test('moving an outlet to another beat puts it last there', () {
    final b = fixtureBook();
    final moved = b.withOutlet(b.outletById['o1']!.copyWith(beatId: 'b-bus'));
    expect(moved.outletsOn('b-bus').map((o) => o.id), ['o4', 'o1']);
    expect(moved.outletsOn('b-mkt').map((o) => o.id), ['o2', 'o3']);
  });

  test('buildVisit keeps only real lines and snapshots the price', () {
    final v = visit(
      'v1',
      'o1',
      's-ravi',
      monday,
      order: {'p-soap': 24, 'p-tea': 0, 'p-bis': -3, 'p-ghost': 5},
      stock: {'p-soap': 4, 'p-ghost': 1},
    );
    expect(v.lines, hasLength(1));
    expect(v.lines.single.priceMinor, 3250);
    expect(v.lines.single.taxBp, 1800);
    expect(v.valueMinor, 78000);
    expect(v.taxMinor, 14040);
    expect(v.stock, {'p-soap': 4});
    expect(v.isProductive, isTrue);
  });

  test(
    'an order with no lines cannot be built; a closed shop has no stock',
    () {
      final products = fixtureBook().productById;
      Visit? make(VisitOutcome o) => buildVisit(
        id: 'x',
        outletId: 'o1',
        salesmanId: 's-ravi',
        day: '2026-12-07',
        at: monday,
        outcome: o,
        orderQty: {'p-soap': 0},
        stock: {'p-soap': 3},
        products: products,
      );
      expect(make(VisitOutcome.ordered), isNull);
      expect(make(VisitOutcome.noOrder)!.stock, {'p-soap': 3});
      expect(make(VisitOutcome.closed)!.stock, isEmpty);
      expect(make(VisitOutcome.noOrder)!.isProductive, isFalse);
    },
  );

  test(
    'a second visit to the same shop on the same day replaces the first',
    () {
      var b = fixtureBook().withVisit(
        visit('v1', 'o1', 's-ravi', monday, order: {'p-soap': 12}),
      );
      b = b.withVisit(visit('v2', 'o1', 's-ravi', monday, order: {'p-tea': 6}));
      expect(b.visits, hasLength(1));
      expect(b.visits.single.id, 'v2');
    },
  );

  test('a shop with visits cannot be removed', () {
    final b = fixtureBook().withVisit(
      visit('v1', 'o1', 's-ravi', monday, order: {'p-soap': 12}),
    );
    expect(identical(b.withoutOutlet('o1'), b), isTrue);
    expect(b.withoutOutlet('o3').outletById.containsKey('o3'), isFalse);
  });

  test('the book survives a JSON round trip', () {
    final b = fixtureBook().withVisit(
      visit(
        'v1',
        'o2',
        's-ravi',
        monday,
        order: {'p-soap': 12, 'p-tea': 6},
        stock: {'p-soap': 2},
      ),
    );
    final back = Book.fromJson(jsonDecode(jsonEncode(b.toJson())));
    expect(jsonEncode(back.toJson()), jsonEncode(b.toJson()));
    expect(back.visits.single.lines, hasLength(2));
    expect(back.beats.first.weekdays, {1, 4});
  });

  test('anything that is not a BeatBook is refused', () {
    expect(() => Book.fromJson(null), throwsFormatException);
    expect(() => Book.fromJson({'format': 'other'}), throwsFormatException);
    expect(
      () => Book.fromJson({'format': 'beatbook', 'version': 99}),
      throwsFormatException,
    );
    expect(
      () => Book.fromJson({
        'format': 'beatbook',
        'version': 1,
        'products': [
          {'id': 1},
        ],
      }),
      throwsFormatException,
    );
  });
}
