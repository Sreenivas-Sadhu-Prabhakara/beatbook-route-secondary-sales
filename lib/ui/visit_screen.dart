import 'package:flutter/material.dart';

import '../domain/book.dart';
import '../domain/money.dart';
import '../domain/route.dart';
import 'common.dart';

/// In the shop: count the shelf, take the order, save the call.
class VisitScreen extends StatefulWidget {
  const VisitScreen({
    required this.outletId,
    required this.salesmanId,
    required this.day,
    super.key,
  });

  final String outletId;
  final String salesmanId;
  final String day;

  @override
  State<VisitScreen> createState() => _VisitScreenState();
}

class _VisitScreenState extends State<VisitScreen> {
  final Map<String, TextEditingController> _stock = {};
  final Map<String, TextEditingController> _order = {};
  final TextEditingController _note = TextEditingController();
  VisitOutcome _outcome = VisitOutcome.ordered;
  Visit? _existing;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final book = BookScope.read(context).book;
    _existing = book.visitAt(widget.outletId, widget.day);
    final e = _existing;
    if (e != null) {
      _outcome = e.outcome;
      _note.text = e.note;
    }
    for (final p in _products(book)) {
      final stock = e?.stock[p.id];
      final qty = e?.lines
          .where((l) => l.productId == p.id)
          .fold(0, (s, l) => s + l.qty);
      _stock[p.id] = TextEditingController(text: stock?.toString() ?? '');
      _order[p.id] = TextEditingController(
        text: qty == null || qty == 0 ? '' : '$qty',
      );
    }
  }

  /// Active products, plus any inactive one already on this visit.
  List<Product> _products(Book book) => [
    for (final p in book.products)
      if (p.active ||
          (_existing?.lines.any((l) => l.productId == p.id) ?? false) ||
          (_existing?.stock.containsKey(p.id) ?? false))
        p,
  ];

  @override
  void dispose() {
    for (final c in [..._stock.values, ..._order.values, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, int> _read(Map<String, TextEditingController> m) => {
    for (final e in m.entries)
      if (int.tryParse(e.value.text.trim()) != null)
        e.key: int.parse(e.value.text.trim()),
  };

  Visit? _draft(Book book, DateTime now) => buildVisit(
    id: _existing?.id ?? BookScope.read(context).newId('v'),
    outletId: widget.outletId,
    salesmanId: widget.salesmanId,
    day: widget.day,
    at: now,
    outcome: _outcome,
    orderQty: _read(_order),
    stock: _read(_stock),
    products: book.productById,
    note: _note.text,
  );

  Future<void> _save() async {
    final store = BookScope.read(context);
    final v = _draft(store.book, store.now());
    if (v == null) {
      showMessage(context, 'Enter a quantity on at least one product.');
      return;
    }
    await store.saveVisit(v);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final outlet = book.outletById[widget.outletId];
    if (outlet == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Shop not found')),
      );
    }
    final c = book.currency;
    final draft = _outcome == VisitOutcome.ordered
        ? _draft(book, store.now())
        : null;
    final stockNow = _read(_stock);

    return Scaffold(
      appBar: AppBar(
        title: Text(outlet.name),
        actions: [
          if (_existing != null)
            IconButton(
              tooltip: 'Delete this visit',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final ok = await confirm(
                  context,
                  title: 'Delete this visit?',
                  body:
                      'The order and stock count for ${outlet.name} on '
                      '${widget.day} are removed from the book.',
                  action: 'Delete',
                );
                if (!ok || !context.mounted) return;
                await store.deleteVisit(_existing!.id);
                if (context.mounted) Navigator.of(context).pop();
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 120),
        children: [
          Text(
            '${widget.day}${outlet.phone.isEmpty ? '' : ' · ${outlet.phone}'}',
          ),
          const SizedBox(height: 12),
          SegmentedButton<VisitOutcome>(
            segments: [
              for (final o in VisitOutcome.values)
                ButtonSegment(value: o, label: Text(o.label)),
            ],
            selected: {_outcome},
            onSelectionChanged: (s) => setState(() => _outcome = s.first),
          ),
          if (_outcome != VisitOutcome.closed) ...[
            const SectionHeader('Shelf stock and order'),
            const Text(
              'Count what is on the shelf first: the suggestion uses the last '
              'count at this shop and what was ordered then.',
            ),
            for (final p in _products(book))
              _ProductRow(
                product: p,
                currency: c,
                stock: _stock[p.id]!,
                order: _order[p.id]!,
                showOrder: _outcome == VisitOutcome.ordered,
                suggestion: stockNow.containsKey(p.id)
                    ? suggestOrder(
                        book: book,
                        outletId: widget.outletId,
                        productId: p.id,
                        day: widget.day,
                        currentStock: stockNow[p.id]!,
                        casePack: p.casePack,
                      )
                    : null,
                onChanged: () => setState(() {}),
              ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            decoration: InputDecoration(
              labelText: _outcome == VisitOutcome.noOrder
                  ? 'Why no order?'
                  : 'Note',
            ),
          ),
        ],
      ),
      bottomSheet: Material(
        elevation: 8,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_outcome == VisitOutcome.ordered)
                  Text(
                    draft == null
                        ? 'No lines yet'
                        : '${draft.lines.length} lines · ${draft.units} units · '
                              '${formatMoney(draft.valueMinor, c)} + tax '
                              '${formatMoney(draft.taxMinor, c)}',
                  ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _save,
                    child: const Text('Save visit'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({
    required this.product,
    required this.currency,
    required this.stock,
    required this.order,
    required this.showOrder,
    required this.suggestion,
    required this.onChanged,
  });

  final Product product;
  final Currency currency;
  final TextEditingController stock;
  final TextEditingController order;
  final bool showOrder;
  final Suggestion? suggestion;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final s = suggestion;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${product.name} · ${formatMoney(product.priceMinor, currency)}'
            '${product.casePack > 1 ? ' · case of ${product.casePack}' : ''}',
            style: t.titleSmall,
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: stock,
                  keyboardType: TextInputType.number,
                  inputFormatters: digitsOnly,
                  decoration: InputDecoration(
                    labelText: 'On shelf: ${product.name}',
                  ),
                  onChanged: (_) => onChanged(),
                ),
              ),
              if (showOrder) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: order,
                    keyboardType: TextInputType.number,
                    inputFormatters: digitsOnly,
                    decoration: InputDecoration(
                      labelText: 'Order: ${product.name}',
                    ),
                    onChanged: (_) => onChanged(),
                  ),
                ),
              ],
            ],
          ),
          if (s != null)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Sold ~${s.sold} since last visit '
                    '(${s.previousStock} + ${s.previousOrder} ordered − '
                    '${s.currentStock} now) → suggest ${s.qty}',
                    style: t.bodySmall,
                  ),
                ),
                if (showOrder && s.qty > 0)
                  TextButton(
                    onPressed: () {
                      order.text = '${s.qty}';
                      onChanged();
                    },
                    child: const Text('Use'),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
