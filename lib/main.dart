import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import 'core/constants.dart';
import 'core/theme.dart';
import 'data/repository.dart';
import 'firebase_options.dart';
import 'screens/dashboard_screen.dart';
import 'screens/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(PayAtApp(repo: await _connect()));
}

/// Uses Firebase when lib/firebase_options.dart holds real keys,
/// otherwise falls back to an on-device demo store.
Future<Repository> _connect() async {
  final options = DefaultFirebaseOptions.currentPlatform;
  if (options.apiKey.startsWith('REPLACE')) {
    debugPrint('Firebase not configured: running in DEMO mode.');
    return DemoRepository.create();
  }
  await Firebase.initializeApp(options: options);
  return FirebaseRepository();
}

class PayAtApp extends StatelessWidget {
  final Repository repo;
  const PayAtApp({super.key, required this.repo});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: StreamBuilder<AppUser?>(
        stream: repo.authChanges(),
        initialData: repo.currentUser,
        builder: (context, snap) {
          final user = snap.data;
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: user == null
                ? LoginScreen(key: const ValueKey('login'), repo: repo)
                : DashboardScreen(
                    key: ValueKey(user.uid),
                    repo: repo,
                    user: user,
                  ),
          );
        },
      ),
    );
  }
}
