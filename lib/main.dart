import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/book_repository.dart';
import 'data/book_store.dart';
import 'ui/common.dart';
import 'ui/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  BookRepository repository;
  try {
    repository = BookRepository(await SharedPreferences.getInstance());
  } on Exception {
    // The day's beat still works without storage; the app says so.
    repository = BookRepository.unavailable();
  }
  runApp(BeatBookApp(store: BookStore(repository)));
}

class BeatBookApp extends StatelessWidget {
  const BeatBookApp({required this.store, super.key});

  final BookStore store;

  @override
  Widget build(BuildContext context) {
    ThemeData theme(Brightness b) => ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFFB45309),
        brightness: b,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
        isDense: true,
      ),
    );
    return BookScope(
      notifier: store,
      child: MaterialApp(
        title: 'BeatBook',
        debugShowCheckedModeBanner: false,
        theme: theme(Brightness.light),
        darkTheme: theme(Brightness.dark),
        home: const HomeScreen(),
      ),
    );
  }
}
