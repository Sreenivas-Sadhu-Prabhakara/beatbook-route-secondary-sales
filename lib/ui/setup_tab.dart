import 'package:flutter/material.dart';

import '../domain/book.dart';
import '../domain/money.dart';
import 'common.dart';

/// The owner sets the book up once: products, salesmen, beats and the shops
/// on each beat in walking order. Then copies it to each salesman's phone.
class SetupTab extends StatelessWidget {
  const SetupTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final c = book.currency;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        ListTile(
          title: Text(
            book.distributor.isEmpty ? 'Distributor name' : book.distributor,
          ),
          subtitle: Text('Currency: ${c.code}'),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () => _editDistributor(context, book),
        ),
        SectionHeader(
          'Salesmen',
          trailing: TextButton(
            onPressed: () => _editSalesman(context, null),
            child: const Text('Add salesman'),
          ),
        ),
        for (final s in book.salesmen)
          ListTile(
            title: Text(s.name),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () => _editSalesman(context, s),
          ),
        SectionHeader(
          'Products',
          trailing: TextButton(
            onPressed: () => _editProduct(context, null),
            child: const Text('Add product'),
          ),
        ),
        for (final p in book.products)
          ListTile(
            title: Text(p.code.isEmpty ? p.name : '${p.name} (${p.code})'),
            subtitle: Text(
              '${formatMoney(p.priceMinor, c)} · tax ${formatRateBp(p.taxBp)}'
              ' · case ${p.casePack}${p.active ? '' : ' · inactive'}',
            ),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () => _editProduct(context, p),
          ),
        SectionHeader(
          'Beats',
          trailing: TextButton(
            onPressed: book.salesmen.isEmpty
                ? null
                : () => _editBeat(context, null),
            child: const Text('Add beat'),
          ),
        ),
        if (book.salesmen.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text('Add a salesman first; every beat belongs to one.'),
          ),
        for (final b in book.beats) _BeatCard(beat: b),
        const SectionHeader('Copy the book to another phone'),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'There is no server. Copy the whole book here, send it to the '
            'salesman yourself, and he restores it on his phone. Restoring '
            'replaces everything on that phone.',
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: () =>
                    copyOut(context, store.exportBook(), 'The whole book'),
                child: const Text('Copy whole book'),
              ),
              OutlinedButton(
                onPressed: () => _restore(context),
                child: const Text('Restore a book'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _restore(BuildContext context) async {
    final store = BookScope.read(context);
    final text = await pasteDialog(
      context,
      title: 'Restore a book',
      hint: 'Paste a copied BeatBook',
      action: 'Replace this book',
    );
    if (text == null || text.trim().isEmpty || !context.mounted) return;
    try {
      await store.importBook(text);
      if (context.mounted) showMessage(context, 'Book restored.');
    } on FormatException catch (e) {
      if (context.mounted) showMessage(context, e.message);
    }
  }
}

// Dialog controllers are left to the garbage collector: disposing them as
// soon as the dialog returns breaks its closing animation, which still
// paints the fields.

Future<void> _editDistributor(BuildContext context, Book book) async {
  final store = BookScope.read(context);
  final name = TextEditingController(text: book.distributor);
  var currency = book.currency;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: const Text('Distributor'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Business name'),
            ),
            const SizedBox(height: 12),
            SegmentedButton<Currency>(
              segments: [
                for (final cur in Currency.values)
                  ButtonSegment(
                    value: cur,
                    label: Text('${cur.symbol} ${cur.code}'),
                  ),
              ],
              selected: {currency},
              onSelectionChanged: (s) => set(() => currency = s.first),
            ),
          ],
        ),
        actions: _actions(c),
      ),
    ),
  );
  if (ok == true) await store.setDistributor(name.text, currency);
}

List<Widget> _actions(BuildContext c, {bool canSave = true}) => [
  TextButton(
    onPressed: () => Navigator.pop(c, false),
    child: const Text('Cancel'),
  ),
  FilledButton(
    onPressed: canSave ? () => Navigator.pop(c, true) : null,
    child: const Text('Save'),
  ),
];

Future<void> _editSalesman(BuildContext context, Salesman? s) async {
  final store = BookScope.read(context);
  final name = TextEditingController(text: s?.name ?? '');
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(s == null ? 'New salesman' : 'Salesman'),
      content: TextField(
        controller: name,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Salesman name'),
      ),
      actions: _actions(c),
    ),
  );
  if (ok == true && name.text.trim().isNotEmpty) {
    await store.saveSalesman(
      Salesman(id: s?.id ?? store.newId('s'), name: name.text.trim()),
    );
  }
}

Future<void> _editProduct(BuildContext context, Product? p) async {
  final store = BookScope.read(context);
  final name = TextEditingController(text: p?.name ?? '');
  final code = TextEditingController(text: p?.code ?? '');
  final price = TextEditingController(
    text: p == null ? '' : plainAmount(p.priceMinor),
  );
  final tax = TextEditingController(
    text: p == null ? '' : formatRateBp(p.taxBp).replaceAll('%', ''),
  );
  final pack = TextEditingController(text: '${p?.casePack ?? 1}');
  var active = p?.active ?? true;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) {
        final priceMinor = parseMoney(price.text);
        final taxBp = tax.text.trim().isEmpty ? 0 : parseRateBp(tax.text);
        final casePack = int.tryParse(pack.text.trim());
        final valid =
            name.text.trim().isNotEmpty &&
            priceMinor != null &&
            taxBp != null &&
            casePack != null &&
            casePack >= 1;
        return AlertDialog(
          title: Text(p == null ? 'New product' : 'Product'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Product name'),
                  onChanged: (_) => set(() {}),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: code,
                  decoration: const InputDecoration(
                    labelText: 'Item / SKU code (optional)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: price,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Price to retailer per unit, before tax',
                    errorText: price.text.isEmpty || priceMinor != null
                        ? null
                        : 'Write it like 24 or 24.50',
                  ),
                  onChanged: (_) => set(() {}),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: tax,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Tax rate % (GST/VAT — check current rules)',
                    errorText: taxBp == null ? '0 to 100' : null,
                  ),
                  onChanged: (_) => set(() {}),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: pack,
                  keyboardType: TextInputType.number,
                  inputFormatters: digitsOnly,
                  decoration: const InputDecoration(
                    labelText: 'Units per case',
                  ),
                  onChanged: (_) => set(() {}),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('On the order form'),
                  value: active,
                  onChanged: (v) => set(() => active = v),
                ),
              ],
            ),
          ),
          actions: _actions(c, canSave: valid),
        );
      },
    ),
  );
  if (ok == true) {
    await store.saveProduct(
      Product(
        id: p?.id ?? store.newId('p'),
        name: name.text.trim(),
        code: code.text.trim(),
        priceMinor: parseMoney(price.text)!,
        taxBp: tax.text.trim().isEmpty ? 0 : parseRateBp(tax.text)!,
        casePack: int.parse(pack.text.trim()),
        active: active,
      ),
    );
  }
}

Future<void> _editBeat(BuildContext context, Beat? b) async {
  final store = BookScope.read(context);
  final book = store.book;
  final name = TextEditingController(text: b?.name ?? '');
  var salesmanId = b?.salesmanId ?? book.salesmen.first.id;
  final days = {...?b?.weekdays};
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text(b == null ? 'New beat' : 'Beat'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Beat name'),
                onChanged: (_) => set(() {}),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: book.salesmanById.containsKey(salesmanId)
                    ? salesmanId
                    : null,
                decoration: const InputDecoration(labelText: 'Salesman'),
                items: [
                  for (final s in book.salesmen)
                    DropdownMenuItem(value: s.id, child: Text(s.name)),
                ],
                onChanged: (v) => set(() => salesmanId = v ?? salesmanId),
              ),
              const SizedBox(height: 10),
              const Text('Runs on'),
              Wrap(
                spacing: 4,
                children: [
                  for (var d = 1; d <= 7; d++)
                    FilterChip(
                      label: Text(weekdayNames[d - 1]),
                      selected: days.contains(d),
                      onSelected: (on) =>
                          set(() => on ? days.add(d) : days.remove(d)),
                    ),
                ],
              ),
            ],
          ),
        ),
        actions: _actions(c, canSave: name.text.trim().isNotEmpty),
      ),
    ),
  );
  if (ok == true) {
    await store.saveBeat(
      Beat(
        id: b?.id ?? store.newId('b'),
        name: name.text.trim(),
        salesmanId: salesmanId,
        weekdays: days,
      ),
    );
  }
}

Future<void> _editOutlet(BuildContext context, String beatId, Outlet? o) async {
  final store = BookScope.read(context);
  final name = TextEditingController(text: o?.name ?? '');
  final phone = TextEditingController(text: o?.phone ?? '');
  final taxId = TextEditingController(text: o?.taxId ?? '');
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text(o == null ? 'New shop' : 'Shop'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Shop name'),
                onChanged: (_) => set(() {}),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: taxId,
                decoration: const InputDecoration(
                  labelText: 'GSTIN / TIN (optional)',
                ),
              ),
            ],
          ),
        ),
        actions: _actions(c, canSave: name.text.trim().isNotEmpty),
      ),
    ),
  );
  if (ok == true) {
    await store.saveOutlet(
      Outlet(
        id: o?.id ?? store.newId('o'),
        name: name.text.trim(),
        beatId: beatId,
        seq: o?.seq ?? 0,
        phone: phone.text.trim(),
        taxId: taxId.text.trim().toUpperCase(),
      ),
    );
  }
}

class _BeatCard extends StatelessWidget {
  const _BeatCard({required this.beat});

  final Beat beat;

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final shops = book.outletsOn(beat.id);
    final days = (beat.weekdays.toList()..sort())
        .map((d) => weekdayNames[d - 1])
        .join(' ');
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Column(
        children: [
          ListTile(
            title: Text(beat.name),
            subtitle: Text(
              '${book.salesmanById[beat.salesmanId]?.name ?? '?'} · '
              '${days.isEmpty ? 'no days set' : days} · ${shops.length} shops',
            ),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () => _editBeat(context, beat),
          ),
          for (var i = 0; i < shops.length; i++)
            ListTile(
              dense: true,
              leading: Text('${i + 1}'),
              title: Text(shops[i].name),
              onTap: () => _editOutlet(context, beat.id, shops[i]),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Earlier in the walk',
                    icon: const Icon(Icons.arrow_upward),
                    onPressed: i == 0
                        ? null
                        : () => store.moveOutlet(shops[i].id, -1),
                  ),
                  IconButton(
                    tooltip: 'Later in the walk',
                    icon: const Icon(Icons.arrow_downward),
                    onPressed: i == shops.length - 1
                        ? null
                        : () => store.moveOutlet(shops[i].id, 1),
                  ),
                  IconButton(
                    tooltip: 'Remove shop',
                    icon: const Icon(Icons.close),
                    onPressed: () async {
                      final removed = await store.deleteOutlet(shops[i].id);
                      if (!removed && context.mounted) {
                        showMessage(
                          context,
                          'Kept: this shop has visits on record.',
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => _editOutlet(context, beat.id, null),
              child: Text('Add shop to ${beat.name}'),
            ),
          ),
        ],
      ),
    );
  }
}
