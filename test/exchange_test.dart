import 'dart:convert';

import 'package:beatbook/domain/exchange.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  test('CSV fields are quoted and formula-safe', () {
    expect(csvField('plain'), 'plain');
    expect(csvField('a,b'), '"a,b"');
    expect(csvField('say "hi"'), '"say ""hi"""');
    expect(csvField('=SUM(A1)'), "'=SUM(A1)");
    expect(csvField('-5'), "'-5");
  });

  test('the orders CSV has one row per line with tax', () {
    final csv = ordersCsv(ravisMonday(), [monday]);
    final rows = csv.trim().split('\r\n');
    expect(rows.first, ordersCsvHeader.join(','));
    expect(rows, hasLength(4)); // header + soap + tea + biscuit
    expect(
      rows[1],
      '2026-12-07,Ravi,Bus Stand,Bus Stand Bakery,,SP100,Soap 100g,12,'
      '32.50,390.00,18,70.20,460.20',
    );
    expect(rows[2], contains(',Tea 250g,6,110.00,660.00,5,33.00,693.00'));
    expect(rows[3], contains('Temple St,Temple Provisions'));
    expect(
      ordersCsv(ravisMonday(), [tuesday]).trim().split('\r\n'),
      hasLength(1),
    );
  });

  test('the outlet tax id is carried into the CSV', () {
    final b = fixtureBook().withVisit(
      visit('v', 'o2', 's-ravi', monday, order: {'p-bis': 1}),
    );
    expect(ordersCsv(b, [monday]), contains('29ABCDE1234F1Z5'));
  });

  test('the day report names the numbers and the missed shops', () {
    final t = daySummaryText(ravisMonday(), 's-ravi', monday);
    expect(t, startsWith('Ravi — beat report 2026-12-07'));
    expect(t, contains('Calls 4/4 scheduled · coverage 75.0%'));
    expect(t, contains('Productive 2 · strike rate 50.0%'));
    expect(t, contains('Lines 3 · LPC 1.5 · units 28'));
    expect(t, contains('Order value ₹1,150 + tax ₹103.20'));
    expect(t, contains('Not visited: Kumar Traders'));
    expect(t, contains('Closed: Balaji Kirana'));
  });

  group('day file merge', () {
    final salesmanPhone = ravisMonday();
    final file = dayFile(salesmanPhone, 's-ravi', monday);

    test('the day file holds only that salesman and day', () {
      final j = jsonDecode(file) as Map;
      expect(j['format'], 'beatbook-day');
      expect((j['visits'] as List), hasLength(4));
      expect(
        jsonDecode(dayFile(salesmanPhone, 's-anil', monday))['visits'],
        isEmpty,
      );
    });

    test('merging adds visits, and merging again changes nothing', () {
      final owner = fixtureBook();
      final r1 = mergeDayFile(owner, file);
      expect(r1.added, 4);
      expect(r1.book.visits, hasLength(4));
      final r2 = mergeDayFile(r1.book, file);
      expect(r2.added, 0);
      expect(r2.unchanged, 4);
      expect(jsonEncode(r2.book.toJson()), jsonEncode(r1.book.toJson()));
    });

    test('the later copy of a shop-day wins', () {
      final owner = mergeDayFile(fixtureBook(), file).book;
      // Ravi goes back to Ganesh Stores later and gets an order.
      final later = salesmanPhone.withVisit(
        visit('v9', 'o1', 's-ravi', monday, order: {'p-tea': 6}, minute: 30),
      );
      final r = mergeDayFile(owner, dayFile(later, 's-ravi', monday));
      expect(r.replaced, 1);
      expect(r.unchanged, 3);
      expect(r.book.visitAt('o1', '2026-12-07')!.isProductive, isTrue);
      // The older copy does not overwrite the newer one.
      final back = mergeDayFile(r.book, file);
      expect(back.replaced, 0);
      expect(back.book.visitAt('o1', '2026-12-07')!.id, 'v9');
    });

    test('visits for shops the owner does not have are skipped', () {
      final owner = fixtureBook().withoutOutlet('o5');
      final r = mergeDayFile(owner, file);
      expect(r.skipped, 1);
      expect(r.added, 3);
    });

    test('anything else is refused', () {
      for (final bad in [
        'hello',
        '{}',
        '[1,2]',
        '{"format":"beatbook-day","version":2,"visits":[]}',
        '{"format":"beatbook-day","version":1,"visits":[{"id":1}]}',
        '{"format":"beatbook-day","version":1,"visits":[{"id":"a",'
            '"outletId":"o1","salesmanId":"s-ravi","day":"2026-13-01",'
            '"at":"2026-12-07T10:00:00Z","outcome":"noOrder"}]}',
      ]) {
        expect(
          () => mergeDayFile(fixtureBook(), bad),
          throwsFormatException,
          reason: bad,
        );
      }
    });
  });
}
