import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/services/auth_service.dart';
import '../../home/presentation/home_page.dart';
import 'sign_in_page.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthService.instance.authState,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        // ലോഗിൻ ചെയ്തിട്ടുണ്ടെങ്കിൽ ഫയർബേസ് കൺട്രോൾ പരിശോധിക്കുന്നു
        if (snapshot.hasData) {
          final user = snapshot.data!;

          return StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance
                .collection('app_settings')
                .doc('global')
                .snapshots(),
            builder: (context, configSnapshot) {
              if (configSnapshot.connectionState == ConnectionState.waiting) {
                return const Scaffold(
                  body: Center(
                    child: CircularProgressIndicator(),
                  ),
                );
              }

              // Firestore-ൽ ഡോക്യുമെന്റ് ഉണ്ടെങ്കിൽ ക്രമീകരണങ്ങൾ പരിശോധിക്കുന്നു
              if (configSnapshot.hasData && configSnapshot.data!.exists) {
                final data = configSnapshot.data!.data() as Map<String, dynamic>?;

                final isAppActive = data?['isAppActive'] ?? true;
                final message = data?['maintenanceMessage'] ?? 'App is currently unavailable.';
                final List<dynamic> allowedEmails = data?['allowedEmails'] ?? [];

                // 1. ആപ്പ് താൽക്കാലികമായി ഓഫാക്കിയിട്ടുണ്ടെങ്കിൽ
                if (!isAppActive) {
                  return BlockScreen(message: message);
                }

                // 2. അലൗഡ് ലിസ്റ്റിൽ ആളുകളുണ്ടെങ്കിൽ, യൂസർ അതിലില്ലെങ്കിൽ ബ്ലോക്ക് ചെയ്യുന്നു
                if (allowedEmails.isNotEmpty && !allowedEmails.contains(user.email)) {
                  return const BlockScreen(
                    message: 'Access Denied. You do not have permission to use this app.',
                  );
                }
              }

              // പ്രശ്നങ്ങളൊന്നുമില്ലെങ്കിൽ ഹോം പേജിലേക്ക് വിടുന്നു
              return const HomePage();
            },
          );
        }

        // ലോഗിൻ ചെയ്തിട്ടില്ലെങ്കിൽ സൈൻ ഇൻ പേജിലേക്ക്
        return const SignInPage();
      },
    );
  }
}

class BlockScreen extends StatelessWidget {
  const BlockScreen({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 64, color: Colors.redAccent),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 24),
              OutlinedButton(
                onPressed: () => AuthService.instance.signOut(),
                child: const Text('Sign Out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}