import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/services/firebase_helper.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_logo.dart';
import '../main_navigation_screen.dart';
import 'auth_screen.dart';

class EmailVerificationScreen extends StatefulWidget {
  final bool emailSentOnEntry;
  final String? initialError;

  const EmailVerificationScreen({
    super.key,
    this.emailSentOnEntry = false,
    this.initialError,
  });

  @override
  State<EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen>
    with WidgetsBindingObserver {
  static const int _resendCooldownSeconds = 60;
  static const Duration _pollInterval = Duration(seconds: 4);

  Timer? _pollTimer;
  Timer? _cooldownTimer;

  bool _isChecking = false;
  bool _isResending = false;
  bool _isSigningOut = false;
  bool _navigated = false;

  int _cooldownRemaining = 0;
  String? _errorMessage;
  String? _infoMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _errorMessage = widget.initialError;

    if (widget.emailSentOnEntry) {
      _infoMessage = 'A verification link has been sent to your email address.';
      _startCooldown();
    } else if (_errorMessage == null) {
      _infoMessage =
          'Please verify your email address before accessing your account.';
    }

    _pollTimer = Timer.periodic(_pollInterval, (_) {
      _checkVerification(silent: true);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkVerification(silent: true);
    }
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _cooldownRemaining = _resendCooldownSeconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldownRemaining <= 1) {
        timer.cancel();
        setState(() => _cooldownRemaining = 0);
      } else {
        setState(() => _cooldownRemaining--);
      }
    });
  }

  Future<void> _checkVerification({required bool silent}) async {
    if (_isChecking || _isSigningOut || _navigated) return;
    if (silent && !mounted) return;

    if (!silent) {
      setState(() {
        _isChecking = true;
        _errorMessage = null;
      });
    } else {
      _isChecking = true;
    }

    final result = await FirebaseHelper().checkEmailVerification();

    if (!mounted || _navigated) {
      _isChecking = false;
      return;
    }

    _isChecking = false;

    if (result.isVerified) {
      _navigated = true;
      _pollTimer?.cancel();
      _cooldownTimer?.cancel();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Email verified! Welcome to Last Pawn.'),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const MainNavigationScreen()),
        (route) => false,
      );
      return;
    }

    if (!silent) {
      setState(() {
        if (result.errorMessage != null) {
          _errorMessage = result.errorMessage;
        } else {
          _infoMessage = null;
          _errorMessage = 'Email is not verified yet. Open the link in your inbox or spam folder, then try again.';
        }
      });
    }
  }

  Future<void> _resendEmail() async {
    if (_isResending || _cooldownRemaining > 0 || _isSigningOut) return;

    setState(() {
      _isResending = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    final error = await FirebaseHelper().sendEmailVerification();

    if (!mounted) return;
    setState(() => _isResending = false);

    if (error == null) {
      setState(() {
        _infoMessage =
            'Verification email sent! Check your inbox and spam folder.';
      });
      _startCooldown();
    } else {
      setState(() => _errorMessage = error);
    }
  }

  Future<void> _signOutToAuthScreen() async {
    if (_isSigningOut) return;
    setState(() => _isSigningOut = true);
    _pollTimer?.cancel();
    _cooldownTimer?.cancel();

    await FirebaseHelper().signOut();
    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const AuthScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final email = FirebaseHelper().currentUser?.email ?? 'your email address';
    final isBusy = _isChecking || _isResending || _isSigningOut;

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
                  const Center(child: AppLogo(size: 72, showBorder: true)),
                  const SizedBox(height: 16),
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: AppColors.gold.withAlpha(30),
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.gold.withAlpha(120)),
                    ),
                    child: const Icon(
                      Icons.mark_email_unread_outlined,
                      color: AppColors.gold,
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'VERIFY YOUR EMAIL',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppColors.gold,
                      letterSpacing: 1.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'We need to confirm this email belongs to you before unlocking your account:',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: AppColors.ivoryMuted),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceCard,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.gold.withAlpha(60)),
                    ),
                    child: Text(
                      email,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ivory,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (_infoMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.success.withAlpha(25),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.success.withAlpha(100),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.info_outline,
                            color: AppColors.success,
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _infoMessage!,
                              style: const TextStyle(
                                color: AppColors.ivory,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  if (_errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.error.withAlpha(25),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.error.withAlpha(110),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.error_outline,
                            color: AppColors.error,
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(
                                color: AppColors.ivory,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  const Text(
                    '1. Open the verification email (check Spam/Junk too).\n'
                    '2. Tap the confirmation link inside.\n'
                    '3. Return here — we auto-detect verification, or tap the button below.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: AppColors.ivoryMuted,
                    ),
                  ),
                  const SizedBox(height: 24),

                  ElevatedButton.icon(
                    onPressed: isBusy
                        ? null
                        : () => _checkVerification(silent: false),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.gold,
                      foregroundColor: AppColors.backgroundDark,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: _isChecking
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.backgroundDark,
                            ),
                          )
                        : const Icon(Icons.verified_outlined, size: 20),
                    label: Text(
                      _isChecking ? 'CHECKING...' : "I'VE VERIFIED MY EMAIL",
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  OutlinedButton.icon(
                    onPressed: isBusy || _cooldownRemaining > 0
                        ? null
                        : _resendEmail,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.ivory,
                      side: BorderSide(
                        color: _cooldownRemaining > 0
                            ? AppColors.ivoryMuted.withAlpha(60)
                            : AppColors.gold,
                        width: 1.2,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: _isResending
                        ? const SizedBox(
                            height: 16,
                            width: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.gold,
                            ),
                          )
                        : const Icon(
                            Icons.send_outlined,
                            size: 18,
                            color: AppColors.gold,
                          ),
                    label: Text(
                      _cooldownRemaining > 0
                          ? 'Resend Email in ${_cooldownRemaining}s'
                          : 'Resend Verification Email',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Divider(color: AppColors.surfaceCard),
                  const SizedBox(height: 8),

                  TextButton.icon(
                    onPressed: _isSigningOut ? null : _signOutToAuthScreen,
                    icon: const Icon(
                      Icons.logout,
                      size: 18,
                      color: AppColors.ivoryMuted,
                    ),
                    label: Text(
                      _isSigningOut
                          ? 'Signing out...'
                          : 'Use a Different Account',
                      style: const TextStyle(
                        color: AppColors.ivoryMuted,
                        fontSize: 12,
                      ),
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
