import 'package:flutter/material.dart';

import '../domain/book.dart';
import '../domain/exchange.dart';
import '../domain/metrics.dart';
import '../domain/money.dart';
import 'common.dart';

enum Period {
  today('Today'),
  week('Last 7 days'),
  month('This month');

  const Period(this.label);
  final String label;

  List<DateTime> days(DateTime now) => switch (this) {
    Period.today => [DateTime(now.year, now.month, now.day)],
    Period.week => daysBetween(DateTime(now.year, now.month, now.day - 6), now),
    Period.month => daysBetween(DateTime(now.year, now.month), now),
  };
}

/// The owner's view: every salesman's calls and productivity, and what sold.
class OwnerTab extends StatefulWidget {
  const OwnerTab({super.key});

  @override
  State<OwnerTab> createState() => _OwnerTabState();
}

class _OwnerTabState extends State<OwnerTab> {
  Period _period = Period.today;

  Future<void> _import() async {
    final store = BookScope.read(context);
    final text = await pasteDialog(
      context,
      title: 'Import a salesman’s day',
      hint: 'Paste the day file he copied from his phone',
      action: 'Import',
    );
    if (text == null || text.trim().isEmpty || !mounted) return;
    try {
      final r = await store.importDay(text);
      if (mounted) showMessage(context, 'Day imported: ${r.summary}.');
    } on FormatException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final c = book.currency;
    final days = _period.days(store.now());
    final r = rollup(book, days);
    final skus = skuSales(book, days);

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: SegmentedButton<Period>(
            segments: [
              for (final p in Period.values)
                ButtonSegment(value: p, label: Text(p.label)),
            ],
            selected: {_period},
            onSelectionChanged: (s) => setState(() => _period = s.first),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Text('${dayKey(days.first)} to ${dayKey(days.last)}'),
        ),
        const SectionHeader('All salesmen'),
        _metrics(r.total, c),
        for (final row in r.rows) ...[
          SectionHeader(row.salesman.name),
          _metrics(row.p, c),
        ],
        const SectionHeader('Secondary sales by product'),
        if (skus.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text('No orders in this period.'),
          ),
        for (final s in skus)
          ListTile(
            dense: true,
            title: Text(s.code.isEmpty ? s.name : '${s.name} (${s.code})'),
            subtitle: Text('${s.units} units · ${s.outlets} shops'),
            trailing: Text(formatMoney(s.valueMinor, c)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.download),
                label: const Text('Copy orders CSV'),
                onPressed: () =>
                    copyOut(context, ordersCsv(book, days), 'Orders CSV'),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.move_to_inbox),
                label: const Text('Import a day'),
                onPressed: _import,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _metrics(Productivity p, Currency c) => StatStrip([
    Stat('coverage', '${p.covered}/${p.scheduled} · ${p.coverage}'),
    Stat('calls', '${p.calls}'),
    Stat('productive', '${p.productive}'),
    Stat('strike rate', p.strikeRate),
    Stat('lines', '${p.lines}'),
    Stat('lines per call', p.linesPerCall),
    Stat('order value', formatMoney(p.valueMinor, c)),
    Stat('tax', formatMoney(p.taxMinor, c)),
    Stat('drop size', formatMoney(p.dropSizeMinor, c)),
  ]);
}
