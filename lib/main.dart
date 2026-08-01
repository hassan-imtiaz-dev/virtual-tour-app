import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'screens/splash_screen.dart';

void main() async {
  // 1. Flutter engine ko initialize karna
  WidgetsFlutterBinding.ensureInitialized();
  
  // 2. Firebase ko initialize karna (Iske baghair error aata hai)
  try {
    await Firebase.initializeApp();
    print("Firebase initialized successfully!");
    runApp(const MyApp());
  } catch (e) {
    print("Firebase initialization error: $e");
    runApp(MaterialApp(
      home: Scaffold(
        body: Center(
          child: Text(
            "Firebase Initialization Error:\n$e",
            style: const TextStyle(color: Colors.red),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ));
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Fairbase Connect',
      theme: ThemeData(
        brightness: Brightness.dark, 
        fontFamily: 'sans-serif',
        primaryColor: const Color(0xFF00C2B2),
        scaffoldBackgroundColor: const Color(0xFF0A121D),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00C2B2),
          secondary: Color(0xFF00C2B2),
        ),
      ),
      home: const SplashScreen(),
    );
  }
}
