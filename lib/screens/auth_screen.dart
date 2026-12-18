import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/tr.dart';
import '../providers/auth_provider.dart';
import '../themes/app_theme.dart';

/// First screen of the app: create an account, or log in to the existing one.
///
/// There is no navigation code here: after a successful registration or log
/// in, GoRouter's redirect opens the app (see app_router.dart).
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  late bool _registering = !context.read<AuthProvider>().hasAccount;
  bool _hidePassword = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = context.read<AuthProvider>();
    String? error;
    try {
      if (_registering) {
        await auth.register(name: _name.text, email: _email.text, password: _password.text);
      } else if (!await auth.login(email: _email.text, password: _password.text)) {
        error = 'Wrong email or password';
      }
    } catch (_) {
      error = 'Could not save the account on this device. Please try again.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  void _switchMode() {
    _formKey.currentState?.reset();
    _password.clear();
    setState(() {
      _registering = !_registering;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasAccount = context.watch<AuthProvider>().hasAccount;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Insets.xxl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Icon(Icons.memory_rounded, size: 40, color: context.colors.primary),
                      ),
                      const SizedBox(height: Insets.lg),
                      TrText(_registering ? 'Create account' : 'Log in', style: context.text.headlineSmall),
                      const SizedBox(height: Insets.xs),
                      TrText(
                        _registering
                            ? 'Register to start building your PC.'
                            : 'Welcome back! Continue building your PC.',
                        style: context.text.bodyMedium?.copyWith(color: context.tokens.textSecondary),
                      ),
                      const SizedBox(height: Insets.xxl),
                      if (_registering) ...[
                        TextFormField(
                          controller: _name,
                          textInputAction: TextInputAction.next,
                          textCapitalization: TextCapitalization.words,
                          autofillHints: const [AutofillHints.name],
                          maxLength: 40,
                          decoration: InputDecoration(labelText: tr('Name'), counterText: ''),
                          validator: AuthProvider.validateName,
                        ),
                        const SizedBox(height: Insets.lg),
                      ],
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autocorrect: false,
                        autofillHints: const [AutofillHints.email],
                        decoration: InputDecoration(labelText: tr('Email')),
                        validator: AuthProvider.validateEmail,
                      ),
                      const SizedBox(height: Insets.lg),
                      TextFormField(
                        controller: _password,
                        obscureText: _hidePassword,
                        textInputAction: TextInputAction.done,
                        autofillHints: [_registering ? AutofillHints.newPassword : AutofillHints.password],
                        onFieldSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: tr('Password'),
                          suffixIcon: IconButton(
                            tooltip: tr(_hidePassword ? 'Show password' : 'Hide password'),
                            icon: Icon(
                              _hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                              size: 20,
                            ),
                            onPressed: () => setState(() => _hidePassword = !_hidePassword),
                          ),
                        ),
                        validator: AuthProvider.validatePassword,
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: Insets.md),
                        TrText(_error!, style: context.text.bodyMedium?.copyWith(color: context.tokens.error)),
                      ],
                      const SizedBox(height: Insets.xxl),
                      FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: TrText(_registering ? 'Create account' : 'Log in'),
                      ),
                      if (hasAccount) ...[
                        const SizedBox(height: Insets.sm),
                        TextButton(
                          onPressed: _busy ? null : _switchMode,
                          child: TrText(_registering ? 'I already have an account' : 'Create a new account'),
                        ),
                      ],
                      const SizedBox(height: Insets.lg),
                      TrText(
                        hasAccount && _registering
                            ? 'The new account replaces the one on this device. Your builds and favorites are kept.'
                            : 'Your account is stored only on this device.',
                        textAlign: TextAlign.center,
                        style: context.text.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
