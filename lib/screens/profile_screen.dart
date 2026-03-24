import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rent_room/providers/auth_provider.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _isLoading = true;
  bool _isDeleting = false;
  bool _isSavingName = false;
  String _name = '';
  String _phoneNumber = '';
  String? _error;

  final _nameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final api = ref.read(apiServiceProvider);
      final response = await api.get<Map<String, dynamic>>('/api/tenants/me');
      final data = response.data;
      if (data != null && mounted) {
        setState(() {
          _name = data['name'] as String? ?? '';
          _phoneNumber = data['phone_number'] as String? ?? '';
          _nameController.text = _name;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _updateName() async {
    final l = AppLocalizations.of(context)!;
    final newName = _nameController.text.trim();
    if (newName.isEmpty || newName.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.profile_nameMinLength)),
      );
      return;
    }
    if (newName == _name) return;

    setState(() => _isSavingName = true);
    try {
      final api = ref.read(apiServiceProvider);
      await api.put<dynamic>('/api/tenants/me', data: {'name': newName});
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_name', newName);
      if (mounted) {
        setState(() => _name = newName);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.profile_nameUpdated)),
        );
      }
    } on DioException catch (e) {
      if (mounted) {
        final detail = (e.response?.data as Map?)?['detail']?.toString() ?? 'Failed to update';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(detail), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSavingName = false);
    }
  }

  Future<void> _deleteAccount() async {
    final l = AppLocalizations.of(context)!;
    final firstConfirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.profile_deleteAccount),
        content: Text(l.profile_deleteWarning),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(l.login_continue),
          ),
        ],
      ),
    );
    if (firstConfirm != true || !mounted) return;

    final secondConfirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.profile_finalConfirm),
        content: Text(l.profile_finalWarning),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l.cancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: Text(l.profile_deleteButton),
          ),
        ],
      ),
    );
    if (secondConfirm != true) return;

    setState(() => _isDeleting = true);
    try {
      final api = ref.read(apiServiceProvider);
      await api.delete<dynamic>('/api/tenants/me');
      await ref.read(authProvider.notifier).logout();
      if (mounted) context.go('/login');
    } catch (e) {
      if (mounted) {
        setState(() => _isDeleting = false);
        final l = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l.profile_failedDelete(e.toString())),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l.profile_title)),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, style: const TextStyle(color: Colors.red)),
                      const SizedBox(height: 12),
                      ElevatedButton(onPressed: _loadProfile, child: Text(l.roomBills_retry)),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.account_circle, size: 80, color: Colors.blue),
                      const SizedBox(height: 16),
                      Center(
                        child: Text(
                          l.profile_accountSettings,
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(height: 32),
                      // Phone number (read-only)
                      TextFormField(
                        initialValue: _phoneNumber,
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: l.profile_phoneLabel,
                          prefixIcon: const Icon(Icons.phone),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Name (editable)
                      TextFormField(
                        controller: _nameController,
                        decoration: InputDecoration(
                          labelText: l.profile_nameLabel,
                          prefixIcon: const Icon(Icons.person),
                          border: const OutlineInputBorder(),
                        ),
                        textCapitalization: TextCapitalization.words,
                      ),
                      const SizedBox(height: 12),
                      _isSavingName
                          ? const Center(child: CircularProgressIndicator())
                          : ElevatedButton(
                              onPressed: _updateName,
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                              child: Text(l.profile_updateName),
                            ),
                      const SizedBox(height: 48),
                      const Divider(),
                      const SizedBox(height: 24),
                      Text(
                        l.profile_dangerZone,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.red,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l.profile_dangerDesc,
                        style: const TextStyle(color: Colors.grey, fontSize: 13),
                      ),
                      const SizedBox(height: 16),
                      _isDeleting
                          ? const Center(child: CircularProgressIndicator())
                          : OutlinedButton.icon(
                              onPressed: _deleteAccount,
                              icon: const Icon(Icons.delete_forever, color: Colors.red),
                              label: Text(
                                l.profile_deleteAccount,
                                style: const TextStyle(color: Colors.red),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: Colors.red),
                                padding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                            ),
                    ],
                  ),
                ),
    );
  }
}
