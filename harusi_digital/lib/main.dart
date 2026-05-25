import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/create_harusi.dart';
import 'screens/login_page.dart';
import 'screens/signup_page.dart';

const _supabaseUrl = 'https://bdbhoyqlzgneewdxrgdw.supabase.co';
const _supabaseAnonKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJkYmhveXFsemduZWV3ZHhyZ2R3Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3Nzg2ODI1MDEsImV4cCI6MjA5NDI1ODUwMX0.GbxzBUI1wdsJr1A3z_n0xe67G1c3fH7pW_cAcxySIwE';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.dumpErrorToConsole(details);
  };

  try {
    await Supabase.initialize(
      url: _supabaseUrl,
      anonKey: _supabaseAnonKey,
      debug: true,
      realtimeClientOptions: const RealtimeClientOptions(
        logLevel: RealtimeLogLevel.error,
      ),
    );

    debugPrint('Supabase initialized successfully');
  } catch (e, st) {
    debugPrint('❌ Supabase startup error: $e');
    debugPrint('$st');
  }

  runZonedGuarded(() {
    runApp(const MyApp());
  }, (error, stackTrace) {
    debugPrint('Unhandled async error: $error');
    debugPrint('$stackTrace');
  });
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Harusi Digital',
      debugShowCheckedModeBanner: false,

      // 🔥 IMPORTANT: forces errors to show instead of silent crash
      builder: (context, child) {
        ErrorWidget.builder = (FlutterErrorDetails details) {
          return Scaffold(
            body: Center(
              child: Text(
                'App crashed:\n\n${details.exception}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.red),
              ),
            ),
          );
        };

        return child!;
      },

      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFC9A96E),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFFAF7F2),
      ),

      initialRoute: '/login',

      routes: {
        '/login': (_) => const LoginPage(),
        '/signup': (_) => const SignupPage(),
        '/create_harusi': (_) => const CreateHarusiPage(),
      },

      onUnknownRoute: (_) => MaterialPageRoute(
        builder: (_) => const LoginPage(),
      ),
    );
  }
}