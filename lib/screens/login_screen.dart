import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';

import 'package:rent_room/models/auth_state.dart';
import 'package:rent_room/providers/auth_provider.dart';
import 'package:rent_room/providers/locale_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneFocusNode = FocusNode();
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    _checkExistingToken();
  }

  Future<void> _checkExistingToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('jwt_token');
    if (token != null && mounted) {
      final role = prefs.getString('user_role') ?? 'tenant';
      context.go(role == 'landlord' ? '/home' : '/tenant-home');
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    _phoneFocusNode.dispose();
    super.dispose();
  }

  String? _validatePhone(String value) {
    final l = AppLocalizations.of(context)!;
    final trimmed = value.trim();
    if (trimmed.isEmpty) return l.login_phoneRequired;
    final localFormat = RegExp(r'^0\d{9}$');
    final intlFormat = RegExp(r'^\+84\d{9}$');
    if (!localFormat.hasMatch(trimmed) && !intlFormat.hasMatch(trimmed)) {
      return l.login_phoneInvalid;
    }
    return null;
  }

  Future<void> _showServerUrlDialog() async {
    final api = ref.read(apiServiceProvider);
    final urlController = TextEditingController(text: api.baseUrl);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Server URL'),
        content: TextField(
          controller: urlController,
          decoration: const InputDecoration(
            hintText: 'https://example.lhr.life',
            border: OutlineInputBorder(),
          ),
          keyboardType: TextInputType.url,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final url = urlController.text.trim();
              if (url.isNotEmpty) {
                await api.setBaseUrl(url);
                if (ctx.mounted) {
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Server set to: $url')),
                  );
                }
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    urlController.dispose();
  }

  Future<void> _checkPhone() async {
    final phone = _phoneController.text.trim();
    final error = _validatePhone(phone);
    if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    await ref.read(authProvider.notifier).checkPhone(phone);
  }

  Future<void> _login() async {
    final l = AppLocalizations.of(context)!;
    final password = _passwordController.text;
    if (password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.login_passwordHint)),
      );
      return;
    }
    final success = await ref.read(authProvider.notifier).login(password);
    if (success && mounted) {
      await _handlePostAuth();
    }
  }

  Future<void> _register() async {
    final l = AppLocalizations.of(context)!;
    final password = _passwordController.text;
    if (password.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.login_passwordTooShort)),
      );
      return;
    }
    final success = await ref.read(authProvider.notifier).register(password);
    if (success && mounted) {
      await _handlePostAuth();
    }
  }

  Future<void> _handlePostAuth() async {
    final prefs = await SharedPreferences.getInstance();
    final role = prefs.getString('user_role') ?? 'tenant';
    final userName = prefs.getString('user_name') ?? '';
    if (mounted) {
      if (role == 'tenant' && userName.isEmpty) {
        _showNameDialog();
      } else {
        context.go(role == 'landlord' ? '/home' : '/tenant-home');
      }
    }
  }

  Future<void> _showNameDialog() async {
    final nameController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final l = AppLocalizations.of(context)!;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(l.login_welcomeDialog),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: nameController,
            decoration: InputDecoration(
              labelText: l.login_yourName,
              hintText: l.login_enterFullName,
              prefixIcon: const Icon(Icons.person),
              border: const OutlineInputBorder(),
            ),
            textCapitalization: TextCapitalization.words,
            validator: (v) {
              if (v == null || v.trim().isEmpty) return l.login_nameRequired;
              if (v.trim().length < 2) return l.login_nameMinLength;
              return null;
            },
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final api = ref.read(apiServiceProvider);
              try {
                await api.put<dynamic>(
                  '/api/tenants/me',
                  data: {'name': nameController.text.trim()},
                );
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('user_name', nameController.text.trim());
                if (ctx.mounted) Navigator.of(ctx).pop();
              } catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text(l.login_failedSaveName(e.toString())), backgroundColor: Colors.red),
                  );
                }
              }
            },
            child: Text(l.login_continue),
          ),
        ],
      ),
    );

    if (mounted) {
      context.go('/tenant-home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final authState = ref.watch(authProvider);
    final phase = authState.phase;
    final showBack = phase != AuthPhase.phone;

    ref.listen<AuthState>(authProvider, (previous, next) {
      if (next.error != null && next.error != previous?.error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.error!),
            backgroundColor: Colors.red,
          ),
        );
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: Text(l.appTitle),
        leading: showBack
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () {
                  _passwordController.clear();
                  ref.read(authProvider.notifier).backToPhone();
                },
              )
            : null,
        actions: [
          IconButton(
            onPressed: () => _showServerUrlDialog(),
            icon: const Icon(Icons.dns),
            tooltip: 'Server URL',
          ),
          IconButton(
            onPressed: () => ref.read(localeProvider.notifier).toggleLocale(),
            icon: const Icon(Icons.language),
            tooltip: 'EN/VI',
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 40),
              const Icon(Icons.home_work, size: 72, color: Colors.blue),
              const SizedBox(height: 24),
              Text(
                _getTitle(l, phase),
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                _getDescription(l, phase, authState.phoneNumber),
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: Colors.grey[600]),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 40),
              ..._buildPhaseWidgets(l, authState),
            ],
          ),
        ),
      ),
    );
  }

  String _getTitle(AppLocalizations l, AuthPhase phase) {
    switch (phase) {
      case AuthPhase.phone:
        return l.login_welcomeTitle;
      case AuthPhase.login:
        return l.login_loginTitle;
      case AuthPhase.registerPassword:
        return l.login_registerTitle;
    }
  }

  String _getDescription(AppLocalizations l, AuthPhase phase, String phone) {
    switch (phase) {
      case AuthPhase.phone:
        return l.login_enterPhone;
      case AuthPhase.login:
        return l.login_loginDesc;
      case AuthPhase.registerPassword:
        return l.login_registerDesc;
    }
  }

  List<Widget> _buildPhaseWidgets(AppLocalizations l, AuthState authState) {
    switch (authState.phase) {
      case AuthPhase.phone:
        return _buildPhonePhase(l, authState);
      case AuthPhase.login:
        return _buildLoginPhase(l, authState);
      case AuthPhase.registerPassword:
        return _buildRegisterPasswordPhase(l, authState);
    }
  }

  List<Widget> _buildPhonePhase(AppLocalizations l, AuthState authState) {
    return [
      TextField(
        controller: _phoneController,
        focusNode: _phoneFocusNode,
        keyboardType: TextInputType.phone,
        enabled: !authState.isLoading,
        decoration: InputDecoration(
          labelText: l.login_phoneLabel,
          hintText: l.login_phoneHint,
          prefixIcon: const Icon(Icons.phone),
          border: const OutlineInputBorder(),
        ),
        onSubmitted: (_) => _checkPhone(),
      ),
      const SizedBox(height: 24),
      FilledButton(
        onPressed: authState.isLoading ? null : _checkPhone,
        child: authState.isLoading
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(l.login_continueButton),
      ),
    ];
  }

  List<Widget> _buildLoginPhase(AppLocalizations l, AuthState authState) {
    return [
      Text(
        authState.phoneNumber,
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Colors.grey[700],
            ),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _passwordController,
        obscureText: _obscurePassword,
        enabled: !authState.isLoading,
        decoration: InputDecoration(
          labelText: l.login_passwordLabel,
          hintText: l.login_passwordHint,
          prefixIcon: const Icon(Icons.lock),
          border: const OutlineInputBorder(),
          suffixIcon: IconButton(
            icon: Icon(
              _obscurePassword ? Icons.visibility : Icons.visibility_off,
            ),
            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
          ),
        ),
        onSubmitted: (_) => _login(),
      ),
      const SizedBox(height: 24),
      FilledButton(
        onPressed: authState.isLoading ? null : _login,
        child: authState.isLoading
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(l.login_loginButton),
      ),
      const SizedBox(height: 16),
      TextButton(
        onPressed: authState.isLoading
            ? null
            : () {
                _passwordController.clear();
                ref.read(authProvider.notifier).state = authState.copyWith(
                  phase: AuthPhase.registerPassword,
                  clearError: true,
                );
              },
        child: Text(l.login_noAccount),
      ),
    ];
  }

  List<Widget> _buildRegisterPasswordPhase(AppLocalizations l, AuthState authState) {
    return [
      Text(
        authState.phoneNumber,
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Colors.grey[700],
            ),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _passwordController,
        obscureText: _obscurePassword,
        enabled: !authState.isLoading,
        decoration: InputDecoration(
          labelText: l.login_passwordLabel,
          hintText: l.login_passwordHint,
          prefixIcon: const Icon(Icons.lock),
          border: const OutlineInputBorder(),
          suffixIcon: IconButton(
            icon: Icon(
              _obscurePassword ? Icons.visibility : Icons.visibility_off,
            ),
            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
          ),
        ),
        onSubmitted: (_) => _register(),
      ),
      const SizedBox(height: 24),
      FilledButton(
        onPressed: authState.isLoading ? null : _register,
        child: authState.isLoading
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(l.login_registerButton),
      ),
      const SizedBox(height: 16),
      TextButton(
        onPressed: authState.isLoading
            ? null
            : () {
                _passwordController.clear();
                ref.read(authProvider.notifier).state = authState.copyWith(
                  phase: AuthPhase.login,
                  clearError: true,
                );
              },
        child: Text(l.login_haveAccount),
      ),
    ];
  }
}
