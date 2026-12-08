/// The distributor's beat book: what is sold, who sells it, which shops sit on
/// which beat on which day, and every store visit recorded against them.
///
/// Immutable value types with JSON round-trip. Every change returns a new
/// [Book]; the store decides when to write it to the phone.
library;

import 'money.dart';

/// `2026-12-08` for a calendar day. Visits are keyed by this, never by a
/// timestamp, so a beat day is a beat day whatever the clock's time zone.
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// Parses a [dayKey] back to a local midnight, or null.
DateTime? parseDayKey(String s) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(s);
  if (m == null) return null;
  final d = DateTime(
    int.parse(m.group(1)!),
    int.parse(m.group(2)!),
    int.parse(m.group(3)!),
  );
  return dayKey(d) == s ? d : null;
}

const List<String> weekdayNames = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.priceMinor,
    this.code = '',
    this.taxBp = 0,
    this.casePack = 1,
    this.active = true,
  });

  final String id;
  final String name;

  /// The distributor's own item code or the principal's SKU code.
  final String code;

  /// Selling price to the retailer, per unit, before tax.
  final int priceMinor;

  /// Tax rate entered by the user. The app does not know GST or VAT rates.
  final int taxBp;

  /// Units per case; suggested orders round up to whole cases.
  final int casePack;

  /// Inactive products stay in old orders but leave the order form.
  final bool active;

  Product copyWith({
    String? name,
    String? code,
    int? priceMinor,
    int? taxBp,
    int? casePack,
    bool? active,
  }) => Product(
    id: id,
    name: name ?? this.name,
    code: code ?? this.code,
    priceMinor: priceMinor ?? this.priceMinor,
    taxBp: taxBp ?? this.taxBp,
    casePack: casePack ?? this.casePack,
    active: active ?? this.active,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'code': code,
    'priceMinor': priceMinor,
    'taxBp': taxBp,
    'casePack': casePack,
    'active': active,
  };

  static Product fromJson(Map<String, Object?> j) => Product(
    id: j['id'] as String,
    name: j['name'] as String,
    code: (j['code'] as String?) ?? '',
    priceMinor: j['priceMinor'] as int,
    taxBp: (j['taxBp'] as int?) ?? 0,
    casePack: (j['casePack'] as int?) ?? 1,
    active: (j['active'] as bool?) ?? true,
  );
}

class Salesman {
  const Salesman({required this.id, required this.name});

  final String id;
  final String name;

  Map<String, Object?> toJson() => {'id': id, 'name': name};

  static Salesman fromJson(Map<String, Object?> j) =>
      Salesman(id: j['id'] as String, name: j['name'] as String);
}

/// A beat: a fixed run of shops one salesman covers on fixed weekdays.
class Beat {
  const Beat({
    required this.id,
    required this.name,
    required this.salesmanId,
    required this.weekdays,
  });

  final String id;
  final String name;
  final String salesmanId;

  /// `DateTime.weekday` values, 1 = Monday … 7 = Sunday.
  final Set<int> weekdays;

  bool runsOn(DateTime day) => weekdays.contains(day.weekday);

  Beat copyWith({String? name, String? salesmanId, Set<int>? weekdays}) => Beat(
    id: id,
    name: name ?? this.name,
    salesmanId: salesmanId ?? this.salesmanId,
    weekdays: weekdays ?? this.weekdays,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'salesmanId': salesmanId,
    'weekdays': (weekdays.toList()..sort()),
  };

  static Beat fromJson(Map<String, Object?> j) => Beat(
    id: j['id'] as String,
    name: j['name'] as String,
    salesmanId: j['salesmanId'] as String,
    weekdays: {
      for (final d in (j['weekdays'] as List? ?? const []))
        if (d is int && d >= 1 && d <= 7) d,
    },
  );
}

/// A retail outlet on a beat, at a fixed position in the walking order.
class Outlet {
  const Outlet({
    required this.id,
    required this.name,
    required this.beatId,
    required this.seq,
    this.phone = '',
    this.taxId = '',
  });

  final String id;
  final String name;
  final String beatId;

  /// Position on the beat; lower is visited first.
  final int seq;
  final String phone;

  /// The retailer's GSTIN or TIN, if they have one. Carried into the export.
  final String taxId;

  Outlet copyWith({
    String? name,
    String? beatId,
    int? seq,
    String? phone,
    String? taxId,
  }) => Outlet(
    id: id,
    name: name ?? this.name,
    beatId: beatId ?? this.beatId,
    seq: seq ?? this.seq,
    phone: phone ?? this.phone,
    taxId: taxId ?? this.taxId,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'beatId': beatId,
    'seq': seq,
    'phone': phone,
    'taxId': taxId,
  };

  static Outlet fromJson(Map<String, Object?> j) => Outlet(
    id: j['id'] as String,
    name: j['name'] as String,
    beatId: j['beatId'] as String,
    seq: j['seq'] as int,
    phone: (j['phone'] as String?) ?? '',
    taxId: (j['taxId'] as String?) ?? '',
  );
}

/// One line on a store order. Price and tax are copied from the product when
/// the order is taken, so a later price change never rewrites a past order.
class OrderLine {
  const OrderLine({
    required this.productId,
    required this.qty,
    required this.priceMinor,
    required this.taxBp,
  });

  final String productId;
  final int qty;
  final int priceMinor;
  final int taxBp;

  int get valueMinor => qty * priceMinor;
  int get taxMinor => taxOn(valueMinor, taxBp);

  Map<String, Object?> toJson() => {
    'productId': productId,
    'qty': qty,
    'priceMinor': priceMinor,
    'taxBp': taxBp,
  };

  static OrderLine fromJson(Map<String, Object?> j) => OrderLine(
    productId: j['productId'] as String,
    qty: j['qty'] as int,
    priceMinor: j['priceMinor'] as int,
    taxBp: (j['taxBp'] as int?) ?? 0,
  );
}

enum VisitOutcome {
  /// The store gave an order.
  ordered('Order taken'),

  /// The store was met but did not order.
  noOrder('No order'),

  /// The store was shut when the salesman arrived.
  closed('Shop closed');

  const VisitOutcome(this.label);
  final String label;

  static VisitOutcome fromName(Object? n) => VisitOutcome.values.firstWhere(
    (v) => v.name == n,
    orElse: () => VisitOutcome.noOrder,
  );
}

/// One store visit on one day: the stock seen on the shelf, the order taken,
/// or why there was none. At most one per outlet per day — recording the
/// store again replaces the earlier visit.
class Visit {
  const Visit({
    required this.id,
    required this.outletId,
    required this.salesmanId,
    required this.day,
    required this.at,
    required this.outcome,
    this.lines = const [],
    this.stock = const {},
    this.note = '',
  });

  final String id;
  final String outletId;
  final String salesmanId;

  /// The beat day, as a [dayKey].
  final String day;

  /// When it was recorded; used to pick the newer copy when merging.
  final DateTime at;
  final VisitOutcome outcome;

  /// Only lines with a quantity above zero are kept.
  final List<OrderLine> lines;

  /// Units counted on the shelf, by product id. Absent = not counted.
  final Map<String, int> stock;
  final String note;

  /// A productive call: an order with at least one line.
  bool get isProductive => outcome == VisitOutcome.ordered && lines.isNotEmpty;

  int get valueMinor => lines.fold(0, (s, l) => s + l.valueMinor);
  int get taxMinor => lines.fold(0, (s, l) => s + l.taxMinor);
  int get units => lines.fold(0, (s, l) => s + l.qty);

  Map<String, Object?> toJson() => {
    'id': id,
    'outletId': outletId,
    'salesmanId': salesmanId,
    'day': day,
    'at': at.toUtc().toIso8601String(),
    'outcome': outcome.name,
    'lines': [for (final l in lines) l.toJson()],
    'stock': stock,
    'note': note,
  };

  static Visit fromJson(Map<String, Object?> j) {
    final day = j['day'] as String;
    if (parseDayKey(day) == null) throw FormatException('bad day $day');
    return Visit(
      id: j['id'] as String,
      outletId: j['outletId'] as String,
      salesmanId: j['salesmanId'] as String,
      day: day,
      at: DateTime.parse(j['at'] as String).toLocal(),
      outcome: VisitOutcome.fromName(j['outcome']),
      lines: [
        for (final l in (j['lines'] as List? ?? const []))
          OrderLine.fromJson((l as Map).cast<String, Object?>()),
      ],
      stock: {
        for (final e in ((j['stock'] as Map?) ?? const {}).entries)
          if (e.value is int) e.key as String: e.value as int,
      },
      note: (j['note'] as String?) ?? '',
    );
  }
}

/// Builds a visit from what was typed on the order form, enforcing the rules
/// every saved visit obeys. Returns null with nothing to save:
/// an "ordered" visit needs at least one line.
///
/// - zero and negative quantities are dropped, as are unknown products;
/// - price and tax are snapshotted from [products];
/// - a store that is closed has no order and no stock count.
Visit? buildVisit({
  required String id,
  required String outletId,
  required String salesmanId,
  required String day,
  required DateTime at,
  required VisitOutcome outcome,
  required Map<String, int> orderQty,
  required Map<String, int> stock,
  required Map<String, Product> products,
  String note = '',
}) {
  final lines = <OrderLine>[];
  if (outcome == VisitOutcome.ordered) {
    for (final e in orderQty.entries) {
      final p = products[e.key];
      if (p == null || e.value <= 0) continue;
      lines.add(
        OrderLine(
          productId: p.id,
          qty: e.value,
          priceMinor: p.priceMinor,
          taxBp: p.taxBp,
        ),
      );
    }
    if (lines.isEmpty) return null;
  }
  return Visit(
    id: id,
    outletId: outletId,
    salesmanId: salesmanId,
    day: day,
    at: at,
    outcome: outcome,
    lines: lines,
    stock: outcome == VisitOutcome.closed
        ? const {}
        : {
            for (final e in stock.entries)
              if (e.value >= 0 && products.containsKey(e.key)) e.key: e.value,
          },
    note: note.trim(),
  );
}

class Book {
  const Book({
    this.distributor = '',
    this.currency = Currency.inr,
    this.products = const [],
    this.salesmen = const [],
    this.beats = const [],
    this.outlets = const [],
    this.visits = const [],
  });

  static const Book empty = Book();

  /// Bumped when the stored shape changes.
  static const int formatVersion = 1;

  final String distributor;
  final Currency currency;
  final List<Product> products;
  final List<Salesman> salesmen;
  final List<Beat> beats;
  final List<Outlet> outlets;
  final List<Visit> visits;

  Map<String, Product> get productById => {for (final p in products) p.id: p};
  Map<String, Outlet> get outletById => {for (final o in outlets) o.id: o};
  Map<String, Beat> get beatById => {for (final b in beats) b.id: b};
  Map<String, Salesman> get salesmanById => {for (final s in salesmen) s.id: s};

  /// Outlets on [beatId], in walking order.
  List<Outlet> outletsOn(String beatId) =>
      outlets.where((o) => o.beatId == beatId).toList()
        ..sort((a, b) => a.seq.compareTo(b.seq));

  Visit? visitAt(String outletId, String day) {
    for (final v in visits) {
      if (v.outletId == outletId && v.day == day) return v;
    }
    return null;
  }

  Book copyWith({
    String? distributor,
    Currency? currency,
    List<Product>? products,
    List<Salesman>? salesmen,
    List<Beat>? beats,
    List<Outlet>? outlets,
    List<Visit>? visits,
  }) => Book(
    distributor: distributor ?? this.distributor,
    currency: currency ?? this.currency,
    products: products ?? this.products,
    salesmen: salesmen ?? this.salesmen,
    beats: beats ?? this.beats,
    outlets: outlets ?? this.outlets,
    visits: visits ?? this.visits,
  );

  static List<T> _upsert<T>(List<T> list, T item, String Function(T) id) {
    final i = list.indexWhere((x) => id(x) == id(item));
    return i < 0 ? [...list, item] : ([...list]..[i] = item);
  }

  Book withProduct(Product p) =>
      copyWith(products: _upsert(products, p, (x) => x.id));
  Book withSalesman(Salesman s) =>
      copyWith(salesmen: _upsert(salesmen, s, (x) => x.id));
  Book withBeat(Beat b) => copyWith(beats: _upsert(beats, b, (x) => x.id));

  /// Adds or edits an outlet. A new outlet, or one moved to another beat,
  /// goes to the end of that beat's walking order.
  Book withOutlet(Outlet o) {
    final old = outletById[o.id];
    var placed = o;
    if (old == null || old.beatId != o.beatId) {
      final onBeat = outletsOn(o.beatId).where((x) => x.id != o.id);
      final last = onBeat.isEmpty ? 0 : onBeat.last.seq;
      placed = o.copyWith(seq: last + 1);
    }
    return copyWith(outlets: _upsert(outlets, placed, (x) => x.id));
  }

  /// Moves an outlet one place earlier (`delta` −1) or later (+1) on its beat
  /// and renumbers the beat 1…n.
  Book moveOutlet(String outletId, int delta) {
    final o = outletById[outletId];
    if (o == null) return this;
    final order = outletsOn(o.beatId);
    final i = order.indexWhere((x) => x.id == outletId);
    final j = i + delta;
    if (j < 0 || j >= order.length) return this;
    order
      ..removeAt(i)
      ..insert(j, o);
    final seqOf = {for (var k = 0; k < order.length; k++) order[k].id: k + 1};
    return copyWith(
      outlets: [
        for (final x in outlets)
          seqOf.containsKey(x.id) ? x.copyWith(seq: seqOf[x.id]) : x,
      ],
    );
  }

  /// Records a visit, replacing any earlier visit to the same outlet that day.
  Book withVisit(Visit v) => copyWith(
    visits: [
      for (final x in visits)
        if (!(x.outletId == v.outletId && x.day == v.day)) x,
      v,
    ],
  );

  Book withoutVisit(String visitId) =>
      copyWith(visits: visits.where((v) => v.id != visitId).toList());

  /// Removes an outlet that has never been visited. Outlets with history are
  /// kept, because the history is the secondary-sales record.
  Book withoutOutlet(String outletId) {
    if (visits.any((v) => v.outletId == outletId)) return this;
    return copyWith(outlets: outlets.where((o) => o.id != outletId).toList());
  }

  Map<String, Object?> toJson() => {
    'format': 'beatbook',
    'version': formatVersion,
    'distributor': distributor,
    'currency': currency.code,
    'products': [for (final x in products) x.toJson()],
    'salesmen': [for (final x in salesmen) x.toJson()],
    'beats': [for (final x in beats) x.toJson()],
    'outlets': [for (final x in outlets) x.toJson()],
    'visits': [for (final x in visits) x.toJson()],
  };

  /// Reads a stored or exported book. Throws [FormatException] on anything
  /// that is not one, so an import never half-replaces a good book.
  static Book fromJson(Object? json) {
    if (json is! Map || json['format'] != 'beatbook') {
      throw const FormatException('Not a BeatBook file');
    }
    if (json['version'] != formatVersion) {
      throw const FormatException('Unsupported BeatBook version');
    }
    List<T> list<T>(String key, T Function(Map<String, Object?>) f) => [
      for (final x in (json[key] as List? ?? const []))
        f((x as Map).cast<String, Object?>()),
    ];
    try {
      return Book(
        distributor: (json['distributor'] as String?) ?? '',
        currency: Currency.fromCode(json['currency']),
        products: list('products', Product.fromJson),
        salesmen: list('salesmen', Salesman.fromJson),
        beats: list('beats', Beat.fromJson),
        outlets: list('outlets', Outlet.fromJson),
        visits: list('visits', Visit.fromJson),
      );
    } on TypeError {
      throw const FormatException('Damaged BeatBook file');
    }
  }
}
