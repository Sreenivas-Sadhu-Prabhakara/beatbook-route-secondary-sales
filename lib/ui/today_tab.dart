import 'package:flutter/material.dart';

import '../domain/book.dart';
import '../domain/exchange.dart';
import '../domain/metrics.dart';
import '../domain/money.dart';
import '../domain/route.dart';
import 'common.dart';
import 'visit_screen.dart';

/// The salesman's screen: today's shops in walking order, what is done, and
/// the day's numbers.
class TodayTab extends StatefulWidget {
  const TodayTab({super.key});

  @override
  State<TodayTab> createState() => _TodayTabState();
}

class _TodayTabState extends State<TodayTab> {
  int _dayOffset = 0;

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    if (book.salesmen.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Add a salesman, a beat and its shops on the Setup tab, '
            'and the day’s route appears here.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final salesmanId = book.salesmanById.containsKey(store.activeSalesmanId)
        ? store.activeSalesmanId!
        : book.salesmen.first.id;
    final now = store.now();
    final day = DateTime(now.year, now.month, now.day + _dayOffset);
    final route = dayRoute(book, salesmanId, day);
    final p = productivityFor(book, salesmanId, [day]);
    final next = nextStop(route);

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: DropdownButtonFormField<String>(
            key: ValueKey(salesmanId),
            initialValue: salesmanId,
            decoration: const InputDecoration(labelText: 'Salesman'),
            items: [
              for (final s in book.salesmen)
                DropdownMenuItem(value: s.id, child: Text(s.name)),
            ],
            onChanged: store.selectSalesman,
          ),
        ),
        Row(
          children: [
            IconButton(
              tooltip: 'Previous day',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => setState(() => _dayOffset--),
            ),
            Expanded(
              child: Text(
                '${weekdayNames[day.weekday - 1]} ${dayKey(day)}'
                '${_dayOffset == 0 ? ' · today' : ''}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: 'Next day',
              icon: const Icon(Icons.chevron_right),
              onPressed: () => setState(() => _dayOffset++),
            ),
          ],
        ),
        StatStrip([
          Stat('calls / scheduled', '${p.calls}/${p.scheduled}'),
          Stat('productive', '${p.productive}'),
          Stat('lines', '${p.lines}'),
          Stat('order value', formatMoney(p.valueMinor, book.currency)),
        ]),
        if (route.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'No beat for this salesman on this day. '
              'Beats and their weekdays are set on the Setup tab.',
              textAlign: TextAlign.center,
            ),
          )
        else ...[
          SectionHeader(
            next == null ? 'Beat done' : 'Next: ${next.outlet.name}',
          ),
          for (final s in route)
            _StopTile(
              stop: s,
              isNext: identical(s, next),
              currency: book.currency,
              onTap: () => _openVisit(s.outlet.id, salesmanId, day),
            ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.add_location_alt_outlined),
                label: const Text('Visit a shop off the route'),
                onPressed: book.outlets.isEmpty
                    ? null
                    : () => _pickOffRoute(salesmanId, day),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.summarize_outlined),
                label: const Text('Copy day report'),
                onPressed: () => copyOut(
                  context,
                  daySummaryText(book, salesmanId, day),
                  'Day report',
                ),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.upload_file),
                label: const Text('Copy day file for owner'),
                onPressed: () => copyOut(
                  context,
                  dayFile(book, salesmanId, day),
                  'Day file',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

extension on _TodayTabState {
  void _openVisit(String outletId, String salesmanId, DateTime day) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VisitScreen(
          outletId: outletId,
          salesmanId: salesmanId,
          day: dayKey(day),
        ),
      ),
    );
  }

  Future<void> _pickOffRoute(String salesmanId, DateTime day) async {
    final book = BookScope.read(context).book;
    final beats = book.beatById;
    final shops = [...book.outlets]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final id = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Which shop?'),
        children: [
          for (final o in shops)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, o.id),
              child: Text('${o.name} · ${beats[o.beatId]?.name ?? ''}'),
            ),
        ],
      ),
    );
    if (id != null && mounted) _openVisit(id, salesmanId, day);
  }
}

class _StopTile extends StatelessWidget {
  const _StopTile({
    required this.stop,
    required this.isNext,
    required this.currency,
    required this.onTap,
  });

  final RouteStop stop;
  final bool isNext;
  final Currency currency;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final v = stop.visit;
    final (IconData icon, Color color, String status) = switch (stop.status) {
      StopStatus.pending => (
        Icons.radio_button_unchecked,
        scheme.outline,
        'To visit',
      ),
      StopStatus.ordered => (
        Icons.check_circle,
        Colors.green.shade700,
        '${v!.lines.length} lines · ${formatMoney(v.valueMinor, currency)}',
      ),
      StopStatus.noOrder => (
        Icons.remove_circle_outline,
        scheme.tertiary,
        'No order',
      ),
      StopStatus.closed => (Icons.block, scheme.error, 'Shop closed'),
    };
    return ListTile(
      selected: isNext,
      leading: CircleAvatar(child: Text('${stop.position}')),
      title: Text(stop.outlet.name),
      subtitle: Text(
        '${stop.beat.name}${stop.offRoute ? ' · off-route' : ''} · $status',
      ),
      trailing: Icon(icon, color: color),
      onTap: onTap,
    );
  }
}
