import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/routing/routes.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/error_retry.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../data/datasources/auth_remote_datasource.dart';
import '../../domain/repositories/auth_repository.dart';
import '../providers/auth_providers.dart';
import '../providers/schools_provider.dart';
import '../widgets/failure_messages.dart';

/// Register screen — 4 states for both school list and submission.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _fullNameCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();
  final TextEditingController _nipCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  String? _selectedSchoolId;

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    _nipCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final String? validationError = Validators.validateRegister(
      fullName: _fullNameCtrl.text,
      email: _emailCtrl.text,
      password: _passwordCtrl.text,
      confirmPassword: _confirmCtrl.text,
      nip: _nipCtrl.text,
      phone: _phoneCtrl.text,
      schoolId: _selectedSchoolId,
    );
    if (validationError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(validationError)),
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    final input = RegisterInput(
      fullName: _fullNameCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      password: _passwordCtrl.text,
      nip: _nipCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      schoolId: _selectedSchoolId!,
    );

    await ref
        .read(authControllerProvider.notifier)
        .register(input);

    if (!mounted) return;
    final AsyncValue<dynamic> result = ref.read(authControllerProvider);
    if (result.hasError) {
      showFailureSnackBar(context, result.error! as Failure);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Account created. Check your email to verify.'),
        ),
      );
      if (mounted) context.go(Routes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<dynamic> authState = ref.watch(authControllerProvider);
    final bool isLoading = authState.isLoading;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Create teacher account'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                TextFormField(
                  controller: _fullNameCtrl,
                  enabled: !isLoading,
                  decoration: const InputDecoration(
                    labelText: 'Full name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (String? v) => Validators.isNonEmpty(v)
                      ? null
                      : 'Full name is required',
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _emailCtrl,
                  enabled: !isLoading,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  validator: (String? v) {
                    if (!Validators.isNonEmpty(v)) {
                      return 'Email is required';
                    }
                    if (!Validators.isValidEmail(v!)) {
                      return 'Enter a valid email';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _passwordCtrl,
                  enabled: !isLoading,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    prefixIcon: Icon(Icons.lock_outline),
                    helperText: 'At least 8 characters',
                  ),
                  validator: (String? v) {
                    if (!Validators.isValidPassword(v ?? '')) {
                      return 'Password must be at least 8 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _confirmCtrl,
                  enabled: !isLoading,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Confirm password',
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                  validator: (String? v) =>
                      v == _passwordCtrl.text ? null : 'Passwords do not match',
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nipCtrl,
                  enabled: !isLoading,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'NIP',
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                  validator: (String? v) {
                    if (!Validators.isNonEmpty(v)) return 'NIP is required';
                    if (!Validators.isValidNip(v!)) return 'NIP must be numeric';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _phoneCtrl,
                  enabled: !isLoading,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Phone',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                  validator: (String? v) {
                    if (!Validators.isNonEmpty(v)) {
                      return 'Phone is required';
                    }
                    if (!Validators.isValidPhone(v!)) {
                      return 'Enter a valid phone number';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                _SchoolDropdown(
                  enabled: !isLoading,
                  selectedId: _selectedSchoolId,
                  onChanged: (String? id) =>
                      setState(() => _selectedSchoolId = id),
                ),
                const SizedBox(height: 24),
                PrimaryButton(
                  label: 'Register',
                  icon: Icons.person_add_alt,
                  loading: isLoading,
                  onPressed: isLoading ? null : _submit,
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    const Text('Already have an account?'),
                    TextButton(
                      onPressed:
                          isLoading ? null : () => context.pop(),
                      child: const Text('Login'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// School dropdown with full 4-state rendering.
class _SchoolDropdown extends ConsumerWidget {
  const _SchoolDropdown({
    required this.enabled,
    required this.selectedId,
    required this.onChanged,
  });

  final bool enabled;
  final String? selectedId;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<SchoolOption>> schools =
        ref.watch(schoolsProvider(''));

    return schools.when(
      loading: () => InputDecorator(
        decoration: const InputDecoration(
          labelText: 'School',
          prefixIcon: Icon(Icons.school_outlined),
        ),
        child: Row(
          children: const <Widget>[
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Text('Loading schools…'),
          ],
        ),
      ),
      error: (Object e, _) => ErrorRetry(
        message: 'Could not load schools.',
        onRetry: () async => ref.invalidate(schoolsProvider('')),
      ),
      data: (List<SchoolOption> list) {
        if (list.isEmpty) {
          return const EmptyState(
            icon: Icons.school_outlined,
            message: 'No schools available. Contact your administrator.',
          );
        }
        return DropdownButtonFormField<String>(
          initialValue: selectedId,
          onChanged: enabled ? onChanged : null,
          decoration: const InputDecoration(
            labelText: 'School',
            prefixIcon: Icon(Icons.school_outlined),
          ),
          items: list
              .map(
                (SchoolOption s) => DropdownMenuItem<String>(
                  value: s.id,
                  child: Text(s.name),
                ),
              )
              .toList(growable: false),
          validator: (String? v) =>
              v == null || v.isEmpty ? 'Pick a school' : null,
        );
      },
    );
  }
}
