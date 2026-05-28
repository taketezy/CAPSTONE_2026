import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'firestore_service.dart';
import 'home_screen.dart';
import 'category_screen.dart';
import 'calendar_screen.dart';
import 'item_register_screen.dart';
import 'calendar_event_screen.dart';
import 'category_add_screen.dart';
import 'calendar_list_screen.dart';
import 'item_management_screen.dart';
import 'memo_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  final FirestoreService _service = FirestoreService();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached ||
        state == AppLifecycleState.paused) {
      _service.setRpiMode('monitoring');
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '소지품 확인 앱',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.pink),
        useMaterial3: true,
      ),
      initialRoute: '/home',
      routes: {
        '/home': (context) => const HomeScreen(),
        '/category': (context) => const CategoryScreen(),
        '/calendar': (context) => const CalendarScreen(),
        '/register': (context) => const ItemRegisterScreen(),
        '/calendar_event': (context) => const CalendarEventScreen(),
        '/category_add': (context) => const CategoryAddScreen(),
        '/item_management': (context) => const ItemManagementScreen(),
        '/memo': (context) => const MemoListScreen(),
      },
    );
  }
}
