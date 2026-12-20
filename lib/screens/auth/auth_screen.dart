import 'package:material_ui/material_ui.dart';

import '../../core/services/firebase_helper.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_logo.dart';
import '../main_navigation_screen.dart';
import 'email_verification_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  bool _isSignUp = false;
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _nameController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.redAccent),
    );
  }

  Future<void> _submitForm() async {
    if (_isLoading) return;

    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;
    final name = _nameController.text.trim();

    if (email.isEmpty || password.isEmpty || (_isSignUp && name.isEmpty)) {
      _showError('Please fill in all required fields.');
      return;
    }

    if (!_emailRegex.hasMatch(email)) {
      _showError('Please enter a valid email address.');
      return;
    }

    if (_isSignUp) {
      if (password.length < 6) {
        _showError('Password must be at least 6 characters long.');
        return;
      }
      if (password != confirmPassword) {
        _showError('Passwords do not match.');
        return;
      }
    }

    setState(() => _isLoading = true);

    final EmailAuthResult result;
    if (_isSignUp) {
      result = await FirebaseHelper().signUpWithEmail(email, password, name);
    } else {
      result = await FirebaseHelper().signInWithEmail(email, password);
    }

    if (!mounted) return;
    setState(() => _isLoading = false);

    switch (result.status) {
      case EmailAuthStatus.success:
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const MainNavigationScreen()),
          (route) => false,
        );
        break;
      case EmailAuthStatus.emailVerificationRequired:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => EmailVerificationScreen(
              emailSentOnEntry: result.emailSent,
              initialError: result.message,
            ),
          ),
        );
        break;
      case EmailAuthStatus.error:
        _showError(result.message ?? 'Authentication failed.');
        break;
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() => _isLoading = true);
    final error = await FirebaseHelper().signInWithGoogle();

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (error == null) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const MainNavigationScreen()),
        (route) => false,
      );
    } else if (error != 'Google sign in cancelled') {
      _showError(error);
    }
  }

  Future<void> _continueAsGuest() async {
    setState(() => _isLoading = true);
    await FirebaseHelper().ensureAuthenticated();
    if (!mounted) return;
    setState(() => _isLoading = false);

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const MainNavigationScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 440),
              padding: const EdgeInsets.all(28.0),
              decoration: BoxDecoration(
                color: AppColors.surfaceDark,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: AppColors.gold.withAlpha(100),
                  width: 1.5,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black45,
                    blurRadius: 16,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // App Logo & Header
                  const Center(child: AppLogo(size: 80, showBorder: true)),
                  const SizedBox(height: 16),
                  const Text(
                    'LAST PAWN',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: AppColors.gold,
                      letterSpacing: 2.0,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _isSignUp
                        ? 'Create an account to track Elo & stats'
                        : 'Sign in to access online play & leaderboards',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.ivoryMuted,
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Toggle Sign In / Sign Up
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() => _isSignUp = false),
                          child: Column(
                            children: [
                              Text(
                                'SIGN IN',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: !_isSignUp
                                      ? AppColors.gold
                                      : AppColors.ivoryMuted,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                height: 2,
                                color: !_isSignUp
                                    ? AppColors.gold
                                    : Colors.transparent,
                              ),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() => _isSignUp = true),
                          child: Column(
                            children: [
                              Text(
                                'REGISTER',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: _isSignUp
                                      ? AppColors.gold
                                      : AppColors.ivoryMuted,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                height: 2,
                                color: _isSignUp
                                    ? AppColors.gold
                                    : Colors.transparent,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Form Fields
                  if (_isSignUp) ...[
                    const Text(
                      'Display Name',
                      style: TextStyle(color: AppColors.ivory, fontSize: 12),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _nameController,
                      textInputAction: TextInputAction.next,
                      style: const TextStyle(color: AppColors.ivory),
                      decoration: InputDecoration(
                        hintText: 'e.g. GrandmasterJohn',
                        hintStyle: const TextStyle(color: AppColors.ivoryMuted),
                        filled: true,
                        fillColor: AppColors.surfaceCard,
                        prefixIcon: const Icon(
                          Icons.person_outline,
                          color: AppColors.gold,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  const Text(
                    'Email Address',
                    style: TextStyle(color: AppColors.ivory, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    style: const TextStyle(color: AppColors.ivory),
                    decoration: InputDecoration(
                      hintText: 'player@example.com',
                      hintStyle: const TextStyle(color: AppColors.ivoryMuted),
                      filled: true,
                      fillColor: AppColors.surfaceCard,
                      prefixIcon: const Icon(
                        Icons.email_outlined,
                        color: AppColors.gold,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  const Text(
                    'Password',
                    style: TextStyle(color: AppColors.ivory, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    textInputAction: _isSignUp
                        ? TextInputAction.next
                        : TextInputAction.done,
                    onSubmitted: _isSignUp ? null : (_) => _submitForm(),
                    style: const TextStyle(color: AppColors.ivory),
                    decoration: InputDecoration(
                      hintText: '••••••••',
                      hintStyle: const TextStyle(color: AppColors.ivoryMuted),
                      filled: true,
                      fillColor: AppColors.surfaceCard,
                      prefixIcon: const Icon(
                        Icons.lock_outline,
                        color: AppColors.gold,
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: AppColors.ivoryMuted,
                        ),
                        onPressed: () {
                          setState(() => _obscurePassword = !_obscurePassword);
                        },
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  if (_isSignUp) ...[
                    const SizedBox(height: 16),
                    const Text(
                      'Confirm Password',
                      style: TextStyle(color: AppColors.ivory, fontSize: 12),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _confirmPasswordController,
                      obscureText: _obscureConfirmPassword,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submitForm(),
                      style: const TextStyle(color: AppColors.ivory),
                      decoration: InputDecoration(
                        hintText: '••••••••',
                        hintStyle: const TextStyle(color: AppColors.ivoryMuted),
                        filled: true,
                        fillColor: AppColors.surfaceCard,
                        prefixIcon: const Icon(
                          Icons.lock_outline,
                          color: AppColors.gold,
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureConfirmPassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            color: AppColors.ivoryMuted,
                          ),
                          onPressed: () {
                            setState(
                              () => _obscureConfirmPassword =
                                  !_obscureConfirmPassword,
                            );
                          },
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'A verification link will be sent to your email after registration.',
                      style: TextStyle(
                        color: AppColors.ivoryMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),

                  // Submit Button
                  ElevatedButton(
                    onPressed: _isLoading ? null : _submitForm,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.gold,
                      foregroundColor: AppColors.backgroundDark,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.backgroundDark,
                            ),
                          )
                        : Text(
                            _isSignUp ? 'CREATE ACCOUNT' : 'SIGN IN',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                          ),
                  ),

                  const SizedBox(height: 20),
                  const Divider(color: AppColors.surfaceCard),
                  const SizedBox(height: 12),

                  // Continue with Google Button
                  OutlinedButton.icon(
                    onPressed: _isLoading ? null : _signInWithGoogle,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.ivory,
                      side: const BorderSide(color: AppColors.gold, width: 1.2),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(
                      Icons.g_mobiledata,
                      size: 26,
                      color: AppColors.gold,
                    ),
                    label: const Text(
                      'Continue with Google',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Continue as Guest Option (Skip Auth)
                  OutlinedButton.icon(
                    onPressed: _isLoading ? null : _continueAsGuest,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.ivory,
                      side: BorderSide(
                        color: AppColors.ivoryMuted.withAlpha(80),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(
                      Icons.no_accounts_outlined,
                      size: 18,
                      color: AppColors.gold,
                    ),
                    label: const Text(
                      'Continue as Guest (Pass & Play Only)',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
