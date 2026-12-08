import 'package:beatbook/domain/book.dart';

/// A small distributor: two salesmen, three products, three beats.
///
/// 2026-12-07 is a Monday, 2026-12-08 a Tuesday.
final DateTime monday = DateTime(2026, 12, 7);
final DateTime tuesday = DateTime(2026, 12, 8);

const soap = Product(
  id: 'p-soap',
  name: 'Soap 100g',
  code: 'SP100',
  priceMinor: 3250, // ₹32.50
  taxBp: 1800,
  casePack: 12,
);
const tea = Product(
  id: 'p-tea',
  name: 'Tea 250g',
  priceMinor: 11000,
  taxBp: 500,
  casePack: 6,
);
const biscuit = Product(id: 'p-bis', name: 'Biscuit', priceMinor: 1000);

Book fixtureBook() {
  var b = const Book(
    distributor: 'Sri Lakshmi Agencies',
    products: [soap, tea, biscuit],
    salesmen: [
      Salesman(id: 's-ravi', name: 'Ravi'),
      Salesman(id: 's-anil', name: 'Anil'),
    ],
    beats: [
      // Ravi: "Market Road" Mon+Thu, "Bus Stand" Mon; Anil: "Temple St" Tue.
      Beat(
        id: 'b-mkt',
        name: 'Market Road',
        salesmanId: 's-ravi',
        weekdays: {1, 4},
      ),
      Beat(id: 'b-bus', name: 'Bus Stand', salesmanId: 's-ravi', weekdays: {1}),
      Beat(id: 'b-tmp', name: 'Temple St', salesmanId: 's-anil', weekdays: {2}),
    ],
  );
  for (final o in const [
    Outlet(id: 'o1', name: 'Ganesh Stores', beatId: 'b-mkt', seq: 0),
    Outlet(
      id: 'o2',
      name: 'Balaji Kirana',
      beatId: 'b-mkt',
      seq: 0,
      taxId: '29ABCDE1234F1Z5',
    ),
    Outlet(id: 'o3', name: 'Kumar Traders', beatId: 'b-mkt', seq: 0),
    Outlet(id: 'o4', name: 'Bus Stand Bakery', beatId: 'b-bus', seq: 0),
    Outlet(id: 'o5', name: 'Temple Provisions', beatId: 'b-tmp', seq: 0),
  ]) {
    b = b.withOutlet(o);
  }
  return b;
}

Visit visit(
  String id,
  String outletId,
  String salesmanId,
  DateTime day, {
  VisitOutcome outcome = VisitOutcome.ordered,
  Map<String, int> order = const {},
  Map<String, int> stock = const {},
  int minute = 0,
}) {
  final b = fixtureBook();
  return buildVisit(
    id: id,
    outletId: outletId,
    salesmanId: salesmanId,
    day: dayKey(day),
    at: day.add(Duration(hours: 10, minutes: minute)),
    outcome: outcome,
    orderQty: order,
    stock: stock,
    products: b.productById,
  )!;
}

/// Ravi's Monday: 4 scheduled shops. Bus Stand Bakery orders 12 soap and 6
/// tea, Ganesh gives no order, Balaji is shut, Kumar is missed, and he drops
/// in on Temple Provisions (Anil's beat) for 10 biscuits.
Book ravisMonday() => fixtureBook()
    .withVisit(
      visit('v1', 'o4', 's-ravi', monday, order: {'p-soap': 12, 'p-tea': 6}),
    )
    .withVisit(
      visit('v2', 'o1', 's-ravi', monday, outcome: VisitOutcome.noOrder),
    )
    .withVisit(
      visit('v3', 'o2', 's-ravi', monday, outcome: VisitOutcome.closed),
    )
    .withVisit(visit('v4', 'o5', 's-ravi', monday, order: {'p-bis': 10}));
