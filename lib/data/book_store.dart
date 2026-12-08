import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../domain/book.dart';
import '../domain/exchange.dart';
import '../domain/money.dart';
import 'book_repository.dart';

/// Holds the one book the app shows and writes each change straight to the
/// phone. All the rules live in `lib/domain/`; this class only decides when
/// to save and where new ids come from.
class BookStore extends ChangeNotifier {
  BookStore(this._repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      _book = _repository.load();

  final BookRepository _repository;
  final DateTime Function() _clock;

  Book _book;
  Book get book => _book;

  DateTime now() => _clock();

  String? _saveError;

  /// Why the last change is not safe on the phone, if it is not.
  String? get warning =>
      _repository.loadError ??
      _saveError ??
      (_repository.isPersistent
          ? null
          : 'This phone gave the app no storage: nothing will be kept.');

  /// The salesman this phone belongs to, chosen on the Today tab.
  String? activeSalesmanId;

  int _seq = 0;
  String newId(String prefix) {
    _seq++;
    return '$prefix-${_clock().microsecondsSinceEpoch.toRadixString(36)}-$_seq';
  }

  Future<void> _commit(Book next) async {
    _book = next;
    notifyListeners();
    final ok = await _repository.save(next);
    final error = ok || !_repository.isPersistent
        ? null
        : 'This phone would not store the last change.';
    if (error != _saveError) {
      _saveError = error;
      notifyListeners();
    }
  }

  void selectSalesman(String? id) {
    activeSalesmanId = id;
    notifyListeners();
  }

  Future<void> setDistributor(String name, Currency currency) =>
      _commit(_book.copyWith(distributor: name.trim(), currency: currency));

  Future<void> saveProduct(Product p) => _commit(_book.withProduct(p));
  Future<void> saveSalesman(Salesman s) => _commit(_book.withSalesman(s));
  Future<void> saveBeat(Beat b) => _commit(_book.withBeat(b));
  Future<void> saveOutlet(Outlet o) => _commit(_book.withOutlet(o));
  Future<void> moveOutlet(String id, int delta) =>
      _commit(_book.moveOutlet(id, delta));

  /// False when the outlet has visits and so was kept.
  Future<bool> deleteOutlet(String id) async {
    final next = _book.withoutOutlet(id);
    if (identical(next, _book)) return false;
    await _commit(next);
    return true;
  }

  Future<void> saveVisit(Visit v) => _commit(_book.withVisit(v));
  Future<void> deleteVisit(String id) => _commit(_book.withoutVisit(id));

  Future<MergeResult> importDay(String text) async {
    final r = mergeDayFile(_book, text);
    await _commit(r.book);
    return r;
  }

  String exportBook() =>
      const JsonEncoder.withIndent(' ').convert(_book.toJson());

  /// Replaces the whole book — used to set a salesman's phone up from the
  /// owner's. Throws [FormatException] and changes nothing on a bad file.
  Future<void> importBook(String text) async {
    final Object? json;
    try {
      json = jsonDecode(text.trim());
    } on FormatException {
      throw const FormatException('That is not a BeatBook file');
    }
    await _commit(Book.fromJson(json));
  }
}
