import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/book.dart';

/// Reads and writes the whole beat book as one JSON document in the phone's
/// own storage. No server, no sync: nothing here opens a socket.
class BookRepository {
  BookRepository(SharedPreferences prefs) : _prefs = prefs;

  /// For a phone that would not hand over storage. The app still works for
  /// the day; it just cannot keep anything, and says so.
  BookRepository.unavailable() : _prefs = null;

  static const String storageKey = 'beatbook.book.v1';

  final SharedPreferences? _prefs;

  bool get isPersistent => _prefs != null;

  /// A missing or unreadable document opens as an empty book rather than an
  /// error; [loadError] says which, so the UI can warn before anything is
  /// written over it.
  String? loadError;

  Book load() {
    final raw = _prefs?.getString(storageKey);
    if (raw == null || raw.isEmpty) return Book.empty;
    try {
      return Book.fromJson(jsonDecode(raw));
    } on FormatException catch (e) {
      loadError = 'The saved book could not be read (${e.message}).';
      return Book.empty;
    }
  }

  Future<bool> save(Book book) async {
    final prefs = _prefs;
    if (prefs == null) return false;
    return prefs.setString(storageKey, jsonEncode(book.toJson()));
  }
}
