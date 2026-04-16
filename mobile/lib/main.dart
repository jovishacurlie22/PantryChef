import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'screens/home_screen.dart';
import 'services/api_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Load the user's saved server URL before anything renders
  await ApiService.loadSavedUrl();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );
  runApp(
    const ProviderScope(
      child: PantryChefApp(),
    ),
  );
}

class PantryChefApp extends StatelessWidget {
  const PantryChefApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PantryChef',
      debugShowCheckedModeBanner: false,
      theme: PantryChefTheme.light,
      darkTheme: PantryChefTheme.dark,
      themeMode: ThemeMode.dark,
      home: const HomeScreen(),
    );
  }
}

class PantryChefTheme {
  static const _seedColor = Color(0xFF4CAF50);
  static const _accentColor = Color(0xFFFFA726);
  static const _backgroundDark = Color(0xFF0F1A0E);
  static const _surfaceDark = Color(0xFF1B2A1A);
  static const _cardDark = Color(0xFF243423);

  static ThemeData get dark => ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _seedColor,
          brightness: Brightness.dark,
          primary: _seedColor,
          secondary: _accentColor,
          surface: _surfaceDark,
          background: _backgroundDark,
        ),
        scaffoldBackgroundColor: _backgroundDark,
        cardColor: _cardDark,
        fontFamily: 'DM Sans',
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          systemOverlayStyle: SystemUiOverlayStyle.light,
          iconTheme: IconThemeData(color: Colors.white),
          titleTextStyle: TextStyle(
            fontFamily: 'Clash Display',
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: _seedColor,
            foregroundColor: Colors.white,
            minimumSize: const Size(double.infinity, 56),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              fontFamily: 'DM Sans',
            ),
          ),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: _cardDark,
          selectedColor: _seedColor.withOpacity(0.3),
          labelStyle: const TextStyle(color: Colors.white70, fontSize: 12),
          side: BorderSide(color: _seedColor.withOpacity(0.3)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        textTheme: const TextTheme(
          displayLarge: TextStyle(fontFamily: 'Clash Display', color: Colors.white),
          displayMedium: TextStyle(fontFamily: 'Clash Display', color: Colors.white),
          titleLarge: TextStyle(fontFamily: 'Clash Display', color: Colors.white, fontWeight: FontWeight.w600),
          titleMedium: TextStyle(fontFamily: 'DM Sans', color: Colors.white, fontWeight: FontWeight.w500),
          bodyLarge: TextStyle(fontFamily: 'DM Sans', color: Colors.white70),
          bodyMedium: TextStyle(fontFamily: 'DM Sans', color: Colors.white60),
          labelLarge: TextStyle(fontFamily: 'DM Sans', color: Colors.white, fontWeight: FontWeight.w500),
        ),
      );

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _seedColor,
          brightness: Brightness.light,
        ),
        fontFamily: 'DM Sans',
      );
}