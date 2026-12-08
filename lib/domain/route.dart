/// The salesman's day: which shops, in which order, and where he stands.
library;

import 'book.dart';

enum StopStatus { pending, ordered, noOrder, closed }

class RouteStop {
  const RouteStop({
    required this.outlet,
    required this.beat,
    required this.position,
    this.visit,
    this.offRoute = false,
  });

  final Outlet outlet;
  final Beat beat;

  /// 1-based place in today's walking order.
  final int position;
  final Visit? visit;

  /// Visited today although its beat does not run today.
  final bool offRoute;

  StopStatus get status {
    final v = visit;
    if (v == null) return StopStatus.pending;
    if (v.isProductive) return StopStatus.ordered;
    return v.outcome == VisitOutcome.closed
        ? StopStatus.closed
        : StopStatus.noOrder;
  }
}

/// The ordered route for [salesmanId] on [day]: every outlet on each of his
/// beats that runs on that weekday, beat by beat (beat name order), shop by
/// shop in walking order. Shops he visited that day from other beats follow
/// at the end, marked off-route, so no visit ever disappears from the list.
List<RouteStop> dayRoute(Book book, String salesmanId, DateTime day) {
  final key = dayKey(day);
  final beats =
      book.beats
          .where((b) => b.salesmanId == salesmanId && b.runsOn(day))
          .toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  final stops = <RouteStop>[];
  final planned = <String>{};
  for (final beat in beats) {
    for (final o in book.outletsOn(beat.id)) {
      if (!planned.add(o.id)) continue;
      stops.add(
        RouteStop(
          outlet: o,
          beat: beat,
          position: stops.length + 1,
          visit: book.visitAt(o.id, key),
        ),
      );
    }
  }
  final beatById = book.beatById;
  final extras =
      book.visits
          .where(
            (v) =>
                v.day == key &&
                v.salesmanId == salesmanId &&
                !planned.contains(v.outletId),
          )
          .toList()
        ..sort((a, b) => a.at.compareTo(b.at));
  for (final v in extras) {
    final o = book.outletById[v.outletId];
    final b = o == null ? null : beatById[o.beatId];
    if (o == null || b == null) continue;
    stops.add(
      RouteStop(
        outlet: o,
        beat: b,
        position: stops.length + 1,
        visit: v,
        offRoute: true,
      ),
    );
  }
  return stops;
}

/// The first planned shop not yet visited, or null when the beat is done.
RouteStop? nextStop(List<RouteStop> route) {
  for (final s in route) {
    if (!s.offRoute && s.status == StopStatus.pending) return s;
  }
  return null;
}

/// What the stock check says to order of one product at one shop.
class Suggestion {
  const Suggestion({
    required this.previousStock,
    required this.previousOrder,
    required this.currentStock,
    required this.sold,
    required this.qty,
  });

  final int previousStock;
  final int previousOrder;
  final int currentStock;

  /// Estimated units the shop sold since the last counted visit.
  final int sold;

  /// Suggested order, rounded up to whole cases.
  final int qty;
}

/// Suggests an order from the shelf count, by the usual norm: the shop should
/// start the next beat cycle holding what it sold in the last one.
///
///     sold      = last count + last order − today's count   (never below 0)
///     suggested = sold − today's count, rounded up to a whole case (≥ 0)
///
/// Needs an earlier visit to the same shop, before [day], that counted this
/// product; otherwise returns null and the salesman orders by judgement. It
/// assumes the last order was delivered in full — a short delivery makes
/// "sold" look larger than it was.
Suggestion? suggestOrder({
  required Book book,
  required String outletId,
  required String productId,
  required String day,
  required int currentStock,
  required int casePack,
}) {
  Visit? prev;
  for (final v in book.visits) {
    if (v.outletId != outletId || v.day.compareTo(day) >= 0) continue;
    if (!v.stock.containsKey(productId)) continue;
    if (prev == null || v.day.compareTo(prev.day) > 0) prev = v;
  }
  if (prev == null || currentStock < 0) return null;
  final prevStock = prev.stock[productId]!;
  final prevOrder = prev.lines
      .where((l) => l.productId == productId)
      .fold(0, (s, l) => s + l.qty);
  final sold = prevStock + prevOrder - currentStock;
  final soldClamped = sold < 0 ? 0 : sold;
  final need = soldClamped - currentStock;
  final pack = casePack < 1 ? 1 : casePack;
  final qty = need <= 0 ? 0 : ((need + pack - 1) ~/ pack) * pack;
  return Suggestion(
    previousStock: prevStock,
    previousOrder: prevOrder,
    currentStock: currentStock,
    sold: soldClamped,
    qty: qty,
  );
}
