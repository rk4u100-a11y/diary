import 'package:flutter/material.dart';
import '../../../core/services/auth_service.dart';

class SignInPage extends StatefulWidget {
  const SignInPage({super.key});

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  bool _isLoading = false;

  Future<void> _handleGoogleSignIn() async {
    setState(() => _isLoading = true);

    try {
      await AuthService.instance.signInWithGoogle();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sign in failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    
    // 1. മെയിൻ ഇമേജ് സൈസ് 30% കൂട്ടി
    final double imageDimension = (size.width * 0.85).clamp(280.0, 360.0);
    
    // 2. സൈൻ ഇൻ ബട്ടന്റെ വീതി ലോഗോയ്ക്ക് അനുയോജ്യമായ രീതിയിൽ കുറച്ചു
    final double buttonWidth = (imageDimension * 0.82).clamp(200.0, 250.0);
    const double buttonHeight = 48.0;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // 1. വലിയ ലോഗോ / ഇമേജ്
                SizedBox(
                  width: imageDimension,
                  height: imageDimension,
                  child: Image.asset(
                    'assets/icon/icon.png',
                    fit: BoxFit.contain,
                  ),
                ),

                // 2. ഇമേജിനും ബട്ടനും ഇടയിലുള്ള ഗ്യാപ്പ് കുറച്ചു
                const SizedBox(height: 24.0),

                // 3. ലോഗോയ്ക്ക് അനുയോജ്യമായ വലിപ്പത്തിലുള്ള സൈൻ ഇൻ ബട്ടൺ
                _isLoading
                    ? const CircularProgressIndicator()
                    : SizedBox(
                        width: buttonWidth,
                        height: buttonHeight,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.white,
                            side: BorderSide(
                              color: Colors.grey.shade400,
                              width: 1.2,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          onPressed: _handleGoogleSignIn,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Image.network(
                                'https://upload.wikimedia.org/wikipedia/commons/thumb/c/c1/Google_%22G%22_logo.svg/1200px-Google_%22G%22_logo.svg.png',
                                height: 22,
                                width: 22,
                                errorBuilder: (context, error, stackTrace) =>
                                    const Icon(Icons.login, size: 22, color: Colors.blueAccent),
                              ),
                              const SizedBox(width: 10),
                              const Text(
                                'Sign in with Google',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black87,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}