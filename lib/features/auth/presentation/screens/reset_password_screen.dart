import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../../../core/routing/routes.dart';
import '../../../../core/utils/validators.dart';
import '../../../../services/supabase_service.dart';
import '../../../../shared/widgets/primary_button.dart';

/// Screen shown after the user taps the password-reset deep link in their email.
///
/// Supabase handles the deep link and exchanges tokens for a session before
/// navigating here (via [AuthChangeEvent.passwordRecovery]). The session is
/// already active when this screen builds — no URI or token parsing needed.
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

enum _Phase { form, submitting, success, error }

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  _Phase _phase = _Phase.form;
  String? _errorMessage;

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _passwordCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  @override
  void dispose() {
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  void _checkSession() {
    final SupabaseService supabase = ref.read(supabaseServiceProvider);
    final sb.User? user = supabase.auth.currentUser;
    if (user == null) {
      _setError('Sesi tidak ditemukan. Silakan minta link reset password baru.');
    }
  }

  void _setError(String message) {
    if (mounted) {
      setState(() {
        _phase = _Phase.error;
        _errorMessage = message;
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _phase = _Phase.submitting);

    try {
      final SupabaseService supabase = ref.read(supabaseServiceProvider);
      await supabase.auth.updateUser(
        sb.UserAttributes(password: _passwordCtrl.text.trim()),
      );

      if (mounted) {
        setState(() => _phase = _Phase.success);
      }
    } on sb.AuthException catch (e) {
      _setError('Gagal mengubah password: ${e.message}');
    } catch (e) {
      _setError('Gagal mengubah password. Silakan coba lagi.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(title: const Text('Reset Password')),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: _buildBody(),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    switch (_phase) {
      case _Phase.submitting:
        return const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Mengubah password...'),
            ],
          ),
        );

      case _Phase.form:
        return Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const SizedBox(height: 16),
                Icon(
                  Icons.lock_reset,
                  size: 56,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  'Buat Password Baru',
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  'Masukkan password baru untuk akun Anda.',
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                TextFormField(
                  controller: _passwordCtrl,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: 'Password Baru',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility
                            : Icons.visibility_off,
                      ),
                      tooltip: _obscurePassword ? 'Tampilkan password' : 'Sembunyikan password',
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                  validator: (String? v) {
                    if (!Validators.isNonEmpty(v)) {
                      return 'Password wajib diisi';
                    }
                    if (!Validators.isValidPassword(v!)) {
                      return 'Password minimal 8 karakter';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _confirmCtrl,
                  obscureText: _obscureConfirm,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'Konfirmasi Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureConfirm
                            ? Icons.visibility
                            : Icons.visibility_off,
                      ),
                      tooltip: _obscureConfirm ? 'Tampilkan password' : 'Sembunyikan password',
                      onPressed: () =>
                          setState(() => _obscureConfirm = !_obscureConfirm),
                    ),
                  ),
                  validator: (String? v) {
                    if (!Validators.isNonEmpty(v)) {
                      return 'Konfirmasi password wajib diisi';
                    }
                    if (v != _passwordCtrl.text) {
                      return 'Password tidak cocok';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 24),
                PrimaryButton(
                  label: 'Ubah Password',
                  icon: Icons.check,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        );

      case _Phase.success:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: 48),
            Icon(
              Icons.check_circle_outline,
              size: 72,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              'Password Berhasil Diubah',
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Silakan login dengan password baru Anda.',
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const Spacer(),
            PrimaryButton(
              label: 'Kembali ke Login',
              icon: Icons.login,
              onPressed: () => context.go(Routes.login),
            ),
            const SizedBox(height: 16),
          ],
        );

      case _Phase.error:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: 48),
            Icon(
              Icons.error_outline,
              size: 72,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 16),
            Text(
              'Link Tidak Valid',
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage ?? 'Terjadi kesalahan.',
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const Spacer(),
            PrimaryButton(
              label: 'Kembali ke Login',
              icon: Icons.login,
              onPressed: () => context.go(Routes.login),
            ),
            const SizedBox(height: 16),
          ],
        );
    }
  }
}
