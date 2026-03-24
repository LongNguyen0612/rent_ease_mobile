import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rent_room/providers/auth_provider.dart';
import 'package:rent_room/providers/rooms_provider.dart';

class LandlordSettingsScreen extends ConsumerStatefulWidget {
  const LandlordSettingsScreen({super.key});

  @override
  ConsumerState<LandlordSettingsScreen> createState() =>
      _LandlordSettingsScreenState();
}

class _LandlordSettingsScreenState
    extends ConsumerState<LandlordSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _bankAccountController = TextEditingController();
  final _bankNameController = TextEditingController();
  final _electricPriceController = TextEditingController();
  final _waterPriceController = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bankAccountController.dispose();
    _bankNameController.dispose();
    _electricPriceController.dispose();
    _waterPriceController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final api = ref.read(apiServiceProvider);
      final response =
          await api.get<Map<String, dynamic>>('/api/landlord/settings');
      final data = response.data;
      if (data != null) {
        _nameController.text = data['name'] as String? ?? '';
        _bankAccountController.text =
            data['bank_account_number'] as String? ?? '';
        _bankNameController.text = data['bank_name'] as String? ?? '';
        _electricPriceController.text =
            (data['electric_price_per_unit'] ?? '').toString();
        _waterPriceController.text =
            (data['water_price_per_unit'] ?? '').toString();
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      final api = ref.read(apiServiceProvider);
      await api.put<dynamic>(
        '/api/landlord/settings',
        data: {
          'name': _nameController.text.trim(),
          'bank_account_number': _bankAccountController.text.trim(),
          'bank_name': _bankNameController.text.trim(),
          'electric_price_per_unit':
              double.parse(_electricPriceController.text.trim()),
          'water_price_per_unit':
              double.parse(_waterPriceController.text.trim()),
        },
      );
      // Refresh rooms to pick up new prices
      ref.read(roomsProvider.notifier).loadRooms();
      if (mounted) {
        final l = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.settings_saved)),
        );
      }
    } on DioException catch (e) {
      final detail = (e.response?.data as Map?)?['detail']?.toString() ??
          'Failed to save settings';
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(detail), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (mounted) {
        final l = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(l.settings_failedSave(e.toString())),
              backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l.settings_title)),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, style: const TextStyle(color: Colors.red)),
                      const SizedBox(height: 12),
                      ElevatedButton(
                          onPressed: _loadSettings,
                          child: Text(l.roomBills_retry)),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l.settings_profile,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _nameController,
                          decoration: InputDecoration(
                            labelText: l.settings_name,
                            border: const OutlineInputBorder(),
                          ),
                          validator: (v) =>
                              (v == null || v.trim().isEmpty) ? l.settings_required : null,
                        ),
                        const SizedBox(height: 24),
                        Text(
                          l.settings_bankInfo,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _bankAccountController,
                          decoration: InputDecoration(
                            labelText: l.settings_bankAccount,
                            border: const OutlineInputBorder(),
                          ),
                          validator: (v) =>
                              (v == null || v.trim().isEmpty) ? l.settings_required : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _bankNameController,
                          decoration: InputDecoration(
                            labelText: l.settings_bankName,
                            hintText: l.settings_bankNameHint,
                            border: const OutlineInputBorder(),
                          ),
                          validator: (v) =>
                              (v == null || v.trim().isEmpty) ? l.settings_required : null,
                        ),
                        const SizedBox(height: 24),
                        Text(
                          l.settings_utilityPrices,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _electricPriceController,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: InputDecoration(
                            labelText: l.settings_electricPrice,
                            border: const OutlineInputBorder(),
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return l.settings_required;
                            final n = double.tryParse(v.trim());
                            if (n == null) return l.settings_invalidNumber;
                            if (n <= 0) return l.settings_mustBePositive;
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _waterPriceController,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: InputDecoration(
                            labelText: l.settings_waterPrice,
                            border: const OutlineInputBorder(),
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return l.settings_required;
                            final n = double.tryParse(v.trim());
                            if (n == null) return l.settings_invalidNumber;
                            if (n <= 0) return l.settings_mustBePositive;
                            return null;
                          },
                        ),
                        const SizedBox(height: 32),
                        _isSaving
                            ? const Center(child: CircularProgressIndicator())
                            : ElevatedButton(
                                onPressed: _save,
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 16),
                                ),
                                child: Text(l.settings_save),
                              ),
                      ],
                    ),
                  ),
                ),
    );
  }
}
