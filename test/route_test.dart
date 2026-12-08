import 'package:beatbook/domain/book.dart';
import 'package:beatbook/domain/route.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  test(
    'the day route is the beats that run that weekday, in walking order',
    () {
      final b = fixtureBook();
      final route = dayRoute(b, 's-ravi', monday);
      // Bus Stand before Market Road (beat name order), shops in seq order.
      expect(route.map((s) => s.outlet.id), ['o4', 'o1', 'o2', 'o3']);
      expect(route.map((s) => s.position), [1, 2, 3, 4]);
      expect(route.every((s) => s.status == StopStatus.pending), isTrue);

      expect(dayRoute(b, 's-ravi', tuesday), isEmpty);
      expect(dayRoute(b, 's-anil', tuesday).map((s) => s.outlet.id), ['o5']);
      // Thursday runs Market Road only.
      expect(
        dayRoute(b, 's-ravi', DateTime(2026, 12, 10)).map((s) => s.outlet.id),
        ['o1', 'o2', 'o3'],
      );
    },
  );

  test('statuses, the next stop and off-route visits', () {
    var b = fixtureBook()
        .withVisit(visit('v1', 'o4', 's-ravi', monday, order: {'p-soap': 12}))
        .withVisit(
          visit('v2', 'o1', 's-ravi', monday, outcome: VisitOutcome.closed),
        )
        .withVisit(visit('v3', 'o5', 's-ravi', monday, order: {'p-bis': 10}));
    var route = dayRoute(b, 's-ravi', monday);
    expect(route.map((s) => s.status), [
      StopStatus.ordered,
      StopStatus.closed,
      StopStatus.pending,
      StopStatus.pending,
      StopStatus.ordered,
    ]);
    expect(route.last.offRoute, isTrue);
    expect(route.last.outlet.id, 'o5');
    expect(nextStop(route)!.outlet.id, 'o2');

    b = b
        .withVisit(
          visit('v4', 'o2', 's-ravi', monday, outcome: VisitOutcome.noOrder),
        )
        .withVisit(
          visit('v5', 'o3', 's-ravi', monday, outcome: VisitOutcome.noOrder),
        );
    route = dayRoute(b, 's-ravi', monday);
    expect(route[2].status, StopStatus.noOrder);
    expect(nextStop(route), isNull);
  });

  group('suggested order from the shelf count', () {
    // Last Monday: 10 soap and 3 tea on the shelf, ordered 24 soap, 6 tea.
    final lastWeek = monday.subtract(const Duration(days: 7));
    final b = fixtureBook().withVisit(
      visit(
        'v0',
        'o1',
        's-ravi',
        lastWeek,
        order: {'p-soap': 24, 'p-tea': 6},
        stock: {'p-soap': 10, 'p-tea': 3, 'p-bis': 5},
      ),
    );

    Suggestion? s(String product, int now, int pack) => suggestOrder(
      book: b,
      outletId: 'o1',
      productId: product,
      day: dayKey(monday),
      currentStock: now,
      casePack: pack,
    );

    test('sold = last count + last order − today; order up to a case', () {
      final soapS = s('p-soap', 14, 12)!;
      expect(soapS.sold, 20); // 10 + 24 − 14
      expect(soapS.qty, 12); // need 6 → one case of 12
      final teaS = s('p-tea', 1, 6)!;
      expect(teaS.sold, 8);
      expect(teaS.qty, 12); // need 7 → two cases of 6
      expect(s('p-tea', 1, 1)!.qty, 7);
    });

    test('more on the shelf than expected suggests nothing', () {
      final x = s('p-bis', 8, 1)!;
      expect(x.sold, 0);
      expect(x.qty, 0);
      expect(s('p-soap', 40, 12)!.qty, 0);
    });

    test('no earlier count, no suggestion', () {
      expect(
        suggestOrder(
          book: b,
          outletId: 'o2',
          productId: 'p-soap',
          day: dayKey(monday),
          currentStock: 3,
          casePack: 12,
        ),
        isNull,
      );
      // A count taken today does not count as "last time".
      expect(
        suggestOrder(
          book: b,
          outletId: 'o1',
          productId: 'p-soap',
          day: dayKey(lastWeek),
          currentStock: 3,
          casePack: 12,
        ),
        isNull,
      );
    });

    test('the latest earlier visit is the one used', () {
      final b2 = b.withVisit(
        visit(
          'v1',
          'o1',
          's-ravi',
          monday.subtract(const Duration(days: 3)),
          outcome: VisitOutcome.noOrder,
          stock: {'p-soap': 30},
        ),
      );
      final x = suggestOrder(
        book: b2,
        outletId: 'o1',
        productId: 'p-soap',
        day: dayKey(monday),
        currentStock: 20,
        casePack: 1,
      )!;
      expect(x.previousStock, 30);
      expect(x.previousOrder, 0);
      expect(x.sold, 10);
      expect(x.qty, 0);
    });
  });
}
