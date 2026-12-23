import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/app_state.dart';
import 'core/theme.dart';
import 'features/consent/consent_screen.dart';
import 'features/auth/phone_sign_in_screen.dart';
import 'features/intro/intro_screen.dart';
import 'shell/home_shell.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  appState.loadLocalPreferences(preferences);
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    appState.setFirebaseStatus(ready: true);
  } catch (error, stackTrace) {
    debugPrint('Firebase 초기화 또는 로그인 실패: $error\n$stackTrace');
    appState.setFirebaseStatus(ready: false, error: error.toString());
  }
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const GyeotbomApp());
}

class GyeotbomApp extends StatelessWidget {
  const GyeotbomApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '곁봄',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: ListenableBuilder(
        listenable: appState,
        builder: (context, _) {
          if (!appState.introCompleted) return const IntroScreen();
          if (!appState.consented) return const ConsentScreen();
          if (!appState.firebaseReady) {
            return _FirebaseUnavailableScreen(error: appState.firebaseError);
          }
          return const PhoneSignInGate();
        },
      ),
    );
  }
}

class PhoneSignInGate extends StatelessWidget {
  const PhoneSignInGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: FirebaseAuth.instance.authStateChanges(),
      initialData: FirebaseAuth.instance.currentUser,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            snapshot.data == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return snapshot.data == null
            ? const PhoneSignInScreen()
            : const HomeShell();
      },
    );
  }
}

class _FirebaseUnavailableScreen extends StatelessWidget {
  const _FirebaseUnavailableScreen({this.error});

  final String? error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off, size: 56),
                const SizedBox(height: 16),
                const Text(
                  'Firebase에 연결할 수 없어요',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(error ?? '인터넷 연결과 Firebase 설정을 확인해 주세요.'),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () async {
                    try {
                      await Firebase.initializeApp(
                        options: DefaultFirebaseOptions.currentPlatform,
                      );
                      appState.setFirebaseStatus(ready: true);
                    } catch (error) {
                      appState.setFirebaseStatus(
                        ready: false,
                        error: error.toString(),
                      );
                    }
                  },
                  child: const Text('다시 시작'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
