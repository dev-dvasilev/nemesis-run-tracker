import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_colors.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/auth/social_auth_widgets.dart';
import '../services/auth_api.dart';
import '../services/biometrics_service.dart';
import '../services/offline_queue.dart';
import '../services/run_api.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey      = GlobalKey<FormState>();
  final _emailCtrl    = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _authApi      = AuthApi();
  final _biometrics   = BiometricsService();

  bool _isLoading       = false;
  bool _showBiometric   = false;
  bool _obscurePassword = true;
  List<BiometricType> _biometricTypes = [];

  @override
  void initState() {
    super.initState();
    _checkBiometrics();
  }

  Future<void> _checkBiometrics() async {
    final enabled   = await _biometrics.isEnabled();
    final available = await _biometrics.isAvailable();
    final prefs     = await SharedPreferences.getInstance();
    final hasToken  = prefs.getString('auth_token') != null;

    if (enabled && available && hasToken) {
      final types = await _biometrics.availableTypes();
      if (mounted) {
        setState(() {
          _showBiometric  = true;
          _biometricTypes = types;
        });
      }
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isLoading = true);
    try {
      final result = await _authApi.login(
        email:    _emailCtrl.text.trim(),
        password: _passwordCtrl.text,
      );
      if (!mounted) return;
      OfflineQueue.replayAll(RunApi());
      await _offerBiometrics(result.userName);
    } catch (e) {
      if (!mounted) return;
      _showError('Login failed: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loginWithGoogle() async {
    setState(() => _isLoading = true);
    try {
      final googleSignIn = GoogleSignIn(scopes: ['email', 'profile']);
      final account      = await googleSignIn.signIn();
      if (account == null) { setState(() => _isLoading = false); return; }

      final auth    = await account.authentication;
      final idToken = auth.idToken;
      if (idToken == null) throw Exception('Could not get Google ID token');

      final result = await _authApi.socialLogin(
        provider:    'google',
        idToken:     idToken,
        email:       account.email,
        displayName: account.displayName,
      );
      if (!mounted) return;
      OfflineQueue.replayAll(RunApi());
      await _offerBiometrics(result.userName);
    } catch (e) {
      if (!mounted) return;
      _showError('Google sign-in failed: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loginWithApple() async {
    setState(() => _isLoading = true);
    try {
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
      );
      final idToken = credential.identityToken;
      if (idToken == null) throw Exception('Could not get Apple identity token');

      final displayName = [credential.givenName, credential.familyName]
          .where((s) => s != null && s.isNotEmpty)
          .join(' ');

      final result = await _authApi.socialLogin(
        provider:    'apple',
        idToken:     idToken,
        email:       credential.email,
        displayName: displayName.isNotEmpty ? displayName : null,
      );
      if (!mounted) return;
      OfflineQueue.replayAll(RunApi());
      await _offerBiometrics(result.userName);
    } catch (e) {
      if (!mounted) return;
      _showError('Apple sign-in failed: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loginWithBiometrics() async {
    final success = await _biometrics.authenticate();
    if (!success) return;
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    if (token == null) {
      if (mounted) _showError('Session expired. Please log in again.');
      return;
    }
    if (mounted) Navigator.pushReplacementNamed(context, '/home');
  }

  Future<void> _offerBiometrics(String userName) async {
    final available = await _biometrics.isAvailable();
    final enabled   = await _biometrics.isEnabled();
    if (!available || enabled) {
      if (mounted) Navigator.pushReplacementNamed(context, '/home', arguments: userName);
      return;
    }

    if (!mounted) return;
    final types   = await _biometrics.availableTypes();
    final hasFace = types.contains(BiometricType.face);
    final label   = hasFace ? 'Face ID' : 'fingerprint';

    if (!mounted) return;
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Enable $label?',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        content: Text(
          'Skip the password next time with $label.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not now', style: TextStyle(color: Colors.white38)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Enable', style: TextStyle(color: AppColors.accent)),
          ),
        ],
      ),
    );

    if (result == true) await _biometrics.setEnabled(true);
    if (mounted) Navigator.pushReplacementNamed(context, '/home', arguments: userName);
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Email ───────────────────────────────────────────
            const Text('Email', style: TextStyle(color: Colors.white70, fontSize: 13)),
            const SizedBox(height: 6),
            TextFormField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(hintText: 'your@email.com'),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Email is required';
                if (!v.contains('@')) return 'Enter a valid email';
                return null;
              },
            ),
            const SizedBox(height: 16),

            // ── Password ─────────────────────────────────────────
            const Text('Password', style: TextStyle(color: Colors.white70, fontSize: 13)),
            const SizedBox(height: 6),
            TextFormField(
              controller: _passwordCtrl,
              obscureText: _obscurePassword,
              decoration: InputDecoration(
                hintText: '••••••••',
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                    color: Colors.white38,
                    size: 20,
                  ),
                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Password is required';
                if (v.length < 6) return 'At least 6 characters';
                return null;
              },
            ),
            const SizedBox(height: 24),

            // ── Log In button ────────────────────────────────────
            ElevatedButton(
              onPressed: _isLoading ? null : _submit,
              child: _isLoading
                  ? const SizedBox(height: 20, width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                  : const Text('Log In', style: TextStyle(fontWeight: FontWeight.w600)),
            ),

            // ── Biometric button ─────────────────────────────────
            if (_showBiometric) ...[
              const SizedBox(height: 12),
              _BiometricButton(
                types: _biometricTypes,
                onTap: _isLoading ? null : _loginWithBiometrics,
              ),
            ],

            const SizedBox(height: 20),
            const OrDivider(),
            const SizedBox(height: 16),

            // ── Social buttons ───────────────────────────────────
            SocialButton(
              onTap:     _isLoading ? null : _loginWithGoogle,
              logoAsset: 'google',
              label:     'Continue with Google',
            ),
            const SizedBox(height: 10),
            FutureBuilder<bool>(
              future: SignInWithApple.isAvailable(),
              builder: (ctx, snap) {
                if (snap.data != true) return const SizedBox.shrink();
                return SocialButton(
                  onTap:     _isLoading ? null : _loginWithApple,
                  logoAsset: 'apple',
                  label:     'Continue with Apple',
                  dark:      true,
                );
              },
            ),

            const SizedBox(height: 20),
            Center(
              child: TextButton(
                onPressed: _isLoading ? null : () =>
                    Navigator.pushReplacementNamed(context, '/signup'),
                child: const Text(
                  "Don't have an account? Sign up",
                  style: TextStyle(color: Colors.white70),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Biometric button (login-screen only) ──────────────────────────────────────

class _BiometricButton extends StatelessWidget {
  final List<BiometricType> types;
  final VoidCallback? onTap;
  const _BiometricButton({required this.types, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final hasFace = types.contains(BiometricType.face);
    final icon    = hasFace ? Icons.face_unlock_outlined : Icons.fingerprint;
    final label   = hasFace ? 'Sign in with Face ID' : 'Sign in with Fingerprint';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.accent.withAlpha(18),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.accent.withAlpha(80)),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, color: AppColors.accent, size: 20),
          const SizedBox(width: 8),
          Text(label,
              style: TextStyle(
                  color: AppColors.accent,
                  fontSize: 14,
                  fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}
