import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/book_store.dart';

/// Hands the book down the tree and rebuilds the screens when it changes.
class BookScope extends InheritedNotifier<BookStore> {
  const BookScope({
    required BookStore super.notifier,
    required super.child,
    super.key,
  });

  static BookStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BookScope>()!.notifier!;

  /// For callbacks that act but need not rebuild.
  static BookStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<BookScope>()!.notifier!;
}

final List<TextInputFormatter> digitsOnly = [
  FilteringTextInputFormatter.digitsOnly,
  LengthLimitingTextInputFormatter(7),
];

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// Puts [text] on the clipboard for the user to paste into their own chat
/// app. The app itself never sends anything.
Future<void> copyOut(BuildContext context, String text, String what) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) {
    showMessage(context, '$what copied — paste it where you need it.');
  }
}

/// Asks for pasted text. Returns null on cancel.
Future<String?> pasteDialog(
  BuildContext context, {
  required String title,
  required String hint,
  required String action,
}) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        maxLines: 6,
        decoration: InputDecoration(hintText: hint),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, controller.text),
          child: Text(action),
        ),
      ],
    ),
  );
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok ?? false;
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.text, {this.trailing, super.key});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 8, 4),
    child: Row(
      children: [
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.titleMedium),
        ),
        ?trailing,
      ],
    ),
  );
}

/// A small labelled number, for the metric strips.
class Stat extends StatelessWidget {
  const Stat(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        Text(label, style: t.bodySmall),
      ],
    );
  }
}

class StatStrip extends StatelessWidget {
  const StatStrip(this.stats, {super.key});

  final List<Stat> stats;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Wrap(spacing: 22, runSpacing: 12, children: stats),
    ),
  );
}
