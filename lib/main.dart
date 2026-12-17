import 'package:flutter/material.dart';

import 'catalog.dart';
import 'notify.dart';
import 'screens/home.dart';
import 'screens/library.dart';
import 'screens/plan.dart';
import 'screens/settings.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final catalog = await Catalog.load();
  final store = await Store.open(catalog);
  await initNotifications();
  if (store.state.remind != null) {
    await scheduleReminders(store.state);
  }
  runApp(PodhodApp(store: store));
}

class PodhodApp extends StatelessWidget {
  final Store store;
  const PodhodApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final mode = switch (store.state.theme) {
          'light' => ThemeMode.light,
          'dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        };
        return MaterialApp(
          title: 'Блин блинский',
          debugShowCheckedModeBanner: false,
          locale: const Locale('ru'),
          theme: ThemeData(
            colorSchemeSeed: const Color(0xFF0E7C86),
            useMaterial3: true,
            brightness: Brightness.light,
          ),
          darkTheme: ThemeData(
            colorSchemeSeed: const Color(0xFF0E7C86),
            useMaterial3: true,
            brightness: Brightness.dark,
          ),
          themeMode: mode,
          home: Shell(store: store),
        );
      },
    );
  }
}

class Shell extends StatefulWidget {
  final Store store;
  const Shell({super.key, required this.store});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(store: widget.store),
      PlanScreen(store: widget.store),
      LibraryScreen(store: widget.store),
      SettingsScreen(store: widget.store),
    ];
    return Scaffold(
      body: SafeArea(child: IndexedStack(index: _tab, children: pages)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Главная'),
          NavigationDestination(icon: Icon(Icons.event_note_outlined), label: 'План'),
          NavigationDestination(icon: Icon(Icons.fitness_center), label: 'Упражнения'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Настройки'),
        ],
      ),
    );
  }
}
