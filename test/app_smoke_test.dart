import 'dart:convert';

import 'package:beatbook/data/book_repository.dart';
import 'package:beatbook/data/book_store.dart';
import 'package:beatbook/domain/book.dart';
import 'package:beatbook/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

/// Drives the real widget tree over a book held in memory, with the clock
/// fixed on Monday 2026-12-07.
Future<BookStore> pumpApp(WidgetTester tester, {Book? book}) async {
  tester.view.physicalSize = const Size(420, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final store = BookStore(
    BookRepository.unavailable(),
    clock: () => monday.add(const Duration(hours: 9)),
  );
  if (book != null) await store.importBook(jsonEncode(book.toJson()));
  await tester.pumpWidget(BeatBookApp(store: store));
  await tester.pumpAndSettle();
  return store;
}

Future<void> tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await tester.tap(f.first);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an empty book opens on Setup and takes a salesman', (
    tester,
  ) async {
    final store = await pumpApp(tester);
    expect(find.textContaining('nothing will be kept'), findsOneWidget);
    expect(
      find.text('Add a salesman first; every beat belongs to one.'),
      findsOneWidget,
    );

    await tap(tester, find.text('Add salesman'));
    await tester.enterText(find.byType(TextField), 'Ravi');
    await tap(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(store.book.salesmen.single.name, 'Ravi');
    expect(find.text('Ravi'), findsOneWidget);
  });

  testWidgets('walk the beat: count, order, save, and the owner sees it', (
    tester,
  ) async {
    final lastWeek = monday.subtract(const Duration(days: 7));
    final store = await pumpApp(
      tester,
      book: fixtureBook().withVisit(
        visit(
          'v0',
          'o4',
          's-ravi',
          lastWeek,
          order: {'p-soap': 24},
          stock: {'p-soap': 10},
        ),
      ),
    );

    // Today: Ravi's Monday, four shops, Bus Stand Bakery first.
    expect(find.text('Next: Bus Stand Bakery'), findsOneWidget);
    expect(find.text('0/4'), findsOneWidget);

    await tap(tester, find.text('Bus Stand Bakery'));
    expect(find.text('Order taken'), findsOneWidget);

    // 14 soap on the shelf: sold 20 since last week, suggest one case.
    await tester.enterText(
      find.widgetWithText(TextField, 'On shelf: Soap 100g'),
      '14',
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('suggest 12'), findsOneWidget);
    await tap(tester, find.widgetWithText(TextButton, 'Use'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Order: Tea 250g'),
      '6',
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('2 lines · 18 units · ₹1,050'), findsOneWidget);

    await tap(tester, find.widgetWithText(FilledButton, 'Save visit'));
    final v = store.book.visitAt('o4', '2026-12-07')!;
    expect(v.units, 18);
    expect(v.stock, {'p-soap': 14});
    expect(find.text('Next: Ganesh Stores'), findsOneWidget);
    expect(find.text('1/4'), findsOneWidget);

    // A no-order call.
    await tap(tester, find.text('Ganesh Stores'));
    await tap(tester, find.text('No order'));
    expect(find.widgetWithText(TextField, 'Order: Soap 100g'), findsNothing);
    await tester.enterText(
      find.widgetWithText(TextField, 'Why no order?'),
      'Stock enough',
    );
    await tap(tester, find.widgetWithText(FilledButton, 'Save visit'));
    expect(store.book.visitAt('o1', '2026-12-07')!.note, 'Stock enough');

    // The owner's rollup for today.
    await tap(tester, find.text('Owner'));
    expect(find.text('2/4 · 50.0%'), findsNWidgets(2)); // total + Ravi
    expect(find.text('50.0%'), findsNWidgets(2)); // strike rate
    expect(find.text('Soap 100g (SP100)'), findsOneWidget);
  });

  testWidgets('an order with no quantities is not saved', (tester) async {
    final store = await pumpApp(tester, book: fixtureBook());
    await tap(tester, find.text('Ganesh Stores'));
    await tap(tester, find.widgetWithText(FilledButton, 'Save visit'));
    expect(
      find.text('Enter a quantity on at least one product.'),
      findsOneWidget,
    );
    expect(store.book.visits, isEmpty);
  });
}
