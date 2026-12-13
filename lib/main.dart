import 'package:firebase_core/firebase_core.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'data/demo.dart';
import 'data/store.dart';
import 'firebase_options.dart';
import 'ui/login.dart';
import 'ui/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar');
  // وضع العرض: لو طلبناه صراحة، أو لو Firebase لسه ما اتربطش (الإعدادات لسه REPLACE_ME)
  final demo = const bool.fromEnvironment('DEMO') ||
      DefaultFirebaseOptions.currentPlatform.apiKey == 'REPLACE_ME';
  if (demo) {
    const role = String.fromEnvironment('DEMO_ROLE', defaultValue: 'مدير');
    runApp(ChangeNotifierProvider(
        create: (_) => Store.demo(demoUser(role), seedDemo), child: const RiveraApp()));
    return;
  }
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(ChangeNotifierProvider(create: (_) => Store(), child: const RiveraApp()));
}

class RiveraApp extends StatelessWidget {
  const RiveraApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF0E7490); // لون مائي يناسب شركة فلاتر
    final base = ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: seed),
      useMaterial3: true,
      fontFamily: 'Tajawal',
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
        isDense: true,
      ),
      cardTheme: const CardThemeData(elevation: 0.5),
    );
    return MaterialApp(
      title: 'RIVERA — إدارة العملاء والصيانة',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar', 'EG'),
      supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: base,
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Store>();
    switch (s.state) {
      case AuthState.loading:
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      case AuthState.signedOut:
        return const LoginScreen();
      case AuthState.notAuthorized:
      case AuthState.inactive:
        return const NotAuthorizedScreen();
      case AuthState.ready:
        return const Shell();
    }
  }
}
