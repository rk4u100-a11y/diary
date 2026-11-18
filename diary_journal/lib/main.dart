import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'features/auth/presentation/auth_gate.dart';
import 'features/onboarding/welcome_guide_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp();

  // യൂസർമാരുടെ എണ്ണവും വിവരങ്ങളും ഓട്ടോമാറ്റിക് ആയി Firebase Dashboard-ലേക്ക് റെക്കോർഡ് ചെയ്യാൻ
  await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(true);

  // ആദ്യമായി ആപ്പ് ഇൻസ്റ്റാൾ ചെയ്ത് തുറക്കുകയാണോ എന്ന് പരിശോധിക്കുന്നു
  final prefs = await SharedPreferences.getInstance();
  final bool seenGuide = prefs.getBool('seen_welcome_guide') ?? false;

  runApp(DiaryApp(showWelcomeGuide: !seenGuide));
}

class DiaryApp extends StatelessWidget {
  final bool showWelcomeGuide;

  const DiaryApp({super.key, required this.showWelcomeGuide});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'My Diary',
      debugShowCheckedModeBanner: false,
      // സ്ക്രീൻ മാറ്റങ്ങളും യൂസർ നാവിഗേഷനും തനിയെ ട്രാക്ക് ചെയ്യാൻ observer നൽകുന്നു
      navigatorObservers: [
        FirebaseAnalyticsObserver(analytics: FirebaseAnalytics.instance),
      ],
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF315EFB),
        ),
      ),
      // ആദ്യ തവണയാണെങ്കിൽ വെൽക്കം സ്ക്രീൻ, അല്ലാത്തപക്ഷം നേരിട്ട് ലോഗിൻ പേജ്
      home: showWelcomeGuide ? const WelcomeGuideScreen() : const AuthGate(),
    );
  }
}