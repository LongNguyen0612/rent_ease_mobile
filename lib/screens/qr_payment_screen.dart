import 'dart:io';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'package:rent_room/models/bill.dart';
import 'package:rent_room/providers/auth_provider.dart';

class QrPaymentScreen extends ConsumerStatefulWidget {
  final Bill bill;

  const QrPaymentScreen({super.key, required this.bill});

  @override
  ConsumerState<QrPaymentScreen> createState() => _QrPaymentScreenState();
}

class _QrPaymentScreenState extends ConsumerState<QrPaymentScreen> {
  /// null = method selection, 'cash' or 'transfer'
  String? _selectedMethod;

  Map<String, dynamic>? _qrData;
  bool _isLoading = false;
  String? _error;

  File? _proofImage;
  bool _isUploading = false;
  String? _uploadResult; // 'success' or 'failed'

  final ImagePicker _picker = ImagePicker();

  Future<void> _loadQrData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final api = ref.read(apiServiceProvider);
    try {
      final response = await api.get<Map<String, dynamic>>(
        '/api/bills/${widget.bill.id}/qr',
      );
      if (mounted) {
        setState(() {
          _qrData = response.data;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        final l = AppLocalizations.of(context)!;
        setState(() {
          _error = l.qr_failed;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1920,
        maxHeight: 1920,
      );
      if (picked != null && mounted) {
        setState(() {
          _proofImage = File(picked.path);
          _uploadResult = null;
        });
      }
    } catch (e) {
      if (mounted) {
        final l = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l.qr_uploadError(e.toString())),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _uploadProof() async {
    if (_proofImage == null) return;

    setState(() {
      _isUploading = true;
      _uploadResult = null;
    });

    final api = ref.read(apiServiceProvider);
    try {
      final formData = FormData.fromMap({
        'image': await MultipartFile.fromFile(
          _proofImage!.path,
          filename: 'proof_${widget.bill.id}.jpg',
        ),
      });

      final response = await api.postMultipart<Map<String, dynamic>>(
        '/api/bills/${widget.bill.id}/upload-proof',
        formData,
      );

      if (mounted) {
        final data = response.data;
        final verified = data?['verified'] == true;

        setState(() {
          _isUploading = false;
          _uploadResult = verified ? 'success' : 'failed';
        });

        if (verified) {
          final l = AppLocalizations.of(context)!;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l.qr_verificationSuccess),
              backgroundColor: Colors.green,
            ),
          );
          // Wait briefly so the user sees the success message
          await Future.delayed(const Duration(milliseconds: 800));
          if (mounted) {
            Navigator.of(context).pop(true);
          }
        }
      }
    } catch (e) {
      if (mounted) {
        final l = AppLocalizations.of(context)!;
        setState(() {
          _isUploading = false;
          _uploadResult = 'failed';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l.qr_uploadError(e.toString())),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _handleCashPayment() async {
    final l = AppLocalizations.of(context)!;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.pay_cashConfirmTitle),
        content: Text(l.pay_cashConfirmMsg),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l.cancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l.bills_confirm),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final api = ref.read(apiServiceProvider);
    try {
      await api.post(
        '/api/bills/${widget.bill.id}/mark-pending',
        data: {'payment_method': 'cash'},
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l.pay_cashSuccess),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l.pay_cashError(e.toString())),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  String _fmt(double value) {
    final intVal = value.toInt();
    final s = intVal.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buffer.write(',');
      buffer.write(s[i]);
    }
    return buffer.toString();
  }

  String _buildVietQrUrl(Map<String, dynamic> data) {
    final bankName = Uri.encodeComponent(data['bank_name'] as String? ?? '');
    final account = Uri.encodeComponent(
        data['bank_account_number'] as String? ?? '');
    final rawAmount = data['amount'];
    final amount = rawAmount is num ? rawAmount.toInt() : (double.tryParse(rawAmount.toString()) ?? 0).toInt();
    final content =
        Uri.encodeComponent(data['transfer_content'] as String? ?? '');
    final accountName =
        Uri.encodeComponent(data['landlord_name'] as String? ?? '');
    return 'https://img.vietqr.io/image/$bankName-$account-compact2.jpg'
        '?amount=$amount&addInfo=$content&accountName=$accountName';
  }

  Widget _buildMethodSelection(AppLocalizations l) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 24),
          Text(
            l.pay_chooseMethod,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            l.qr_amount(_fmt(widget.bill.totalAmount)),
            style: const TextStyle(fontSize: 16, color: Colors.blue),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),

          // Cash Payment card
          _PaymentMethodCard(
            icon: Icons.money,
            iconColor: Colors.green,
            title: l.pay_cashOption,
            description: l.pay_cashDesc,
            onTap: _handleCashPayment,
          ),

          const SizedBox(height: 16),

          // Bank Transfer card
          _PaymentMethodCard(
            icon: Icons.account_balance,
            iconColor: Colors.blue,
            title: l.pay_transferOption,
            description: l.pay_transferDesc,
            onTap: () {
              setState(() {
                _selectedMethod = 'transfer';
              });
              _loadQrData();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildUploadProofSection(AppLocalizations l) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Divider with text
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(
            children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  l.qr_orUploadProof,
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const Expanded(child: Divider()),
            ],
          ),
        ),

        // Upload section card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.orange.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: Colors.orange.withValues(alpha: 0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Icon(Icons.upload_file,
                  size: 32, color: Colors.orange),
              const SizedBox(height: 8),
              Text(
                l.qr_uploadProof,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l.qr_uploadProofDesc,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.grey,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 16),

              // Pick image buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isUploading
                          ? null
                          : () => _pickImage(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt),
                      label: Text(l.qr_takePhoto),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isUploading
                          ? null
                          : () => _pickImage(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library),
                      label: Text(l.qr_chooseGallery),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              // Image preview
              if (_proofImage != null) ...[
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.file(
                    _proofImage!,
                    width: double.infinity,
                    height: 200,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 12),

                // Result message
                if (_uploadResult == 'failed') ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                          color: Colors.red.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline,
                            color: Colors.red, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l.qr_verificationFailed,
                            style: const TextStyle(
                              color: Colors.red,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                if (_uploadResult == 'success') ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                          color: Colors.green.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle_outline,
                            color: Colors.green, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l.qr_verificationSuccess,
                            style: const TextStyle(
                              color: Colors.green,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // Upload & Verify button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isUploading ? null : _uploadProof,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: _isUploading
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                l.qr_verifying,
                                style: const TextStyle(fontSize: 14),
                              ),
                            ],
                          )
                        : Text(
                            l.qr_uploadProof,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTransferView(AppLocalizations l) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!,
                style: const TextStyle(color: Colors.red),
                textAlign: TextAlign.center),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                _loadQrData();
              },
              child: Text(l.roomBills_retry),
            ),
          ],
        ),
      );
    }

    if (_qrData == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            l.qr_scanToPay,
            style: const TextStyle(
                fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            l.qr_amount(_fmt(widget.bill.totalAmount)),
            style: const TextStyle(
                fontSize: 16, color: Colors.blue),
          ),
          const SizedBox(height: 20),
          // VietQR image
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              _buildVietQrUrl(_qrData!),
              width: math.min(
                  300,
                  MediaQuery.of(context).size.width - 80),
              height: math.min(
                  300,
                  MediaQuery.of(context).size.width - 80),
              fit: BoxFit.contain,
              loadingBuilder: (context, child, progress) {
                if (progress == null) return child;
                return SizedBox(
                  width: 300,
                  height: 300,
                  child: Center(
                    child: CircularProgressIndicator(
                      value: progress.expectedTotalBytes != null
                          ? progress.cumulativeBytesLoaded /
                              progress.expectedTotalBytes!
                          : null,
                    ),
                  ),
                );
              },
              errorBuilder: (context, error, stack) => Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.qr_code,
                        size: 80, color: Colors.grey),
                    const SizedBox(height: 12),
                    Text(
                      l.qr_unavailable,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          // Bank info card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: Colors.blue.withValues(alpha: 0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.qr_bankDetails,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: Colors.blueGrey),
                ),
                const SizedBox(height: 12),
                _DetailRow(
                  label: l.qr_bank,
                  value:
                      _qrData!['bank_name'] as String? ?? '-',
                ),
                _DetailRow(
                  label: l.qr_account,
                  value: _qrData!['bank_account_number']
                          as String? ??
                      '-',
                  copyable: true,
                ),
                _DetailRow(
                  label: l.qr_accountName,
                  value:
                      _qrData!['landlord_name'] as String? ?? '-',
                ),
                _DetailRow(
                  label: l.qr_amountLabel,
                  value:
                      '${_fmt(widget.bill.totalAmount)} VND',
                  bold: true,
                  copyable: true,
                ),
                _DetailRow(
                  label: l.qr_transferContent,
                  value: _qrData!['transfer_content']
                          as String? ??
                      '-',
                  bold: true,
                  copyable: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            l.qr_afterTransfer,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey, fontSize: 13),
          ),
          // Upload transfer proof section
          _buildUploadProofSection(l),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.qr_title(widget.bill.billingMonth)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (_selectedMethod != null) {
              setState(() {
                _selectedMethod = null;
                _error = null;
                _qrData = null;
                _isLoading = false;
              });
            } else {
              Navigator.of(context).pop();
            }
          },
        ),
      ),
      body: _selectedMethod == null
          ? _buildMethodSelection(l)
          : _buildTransferView(l),
    );
  }
}

class _PaymentMethodCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String description;
  final VoidCallback onTap;

  const _PaymentMethodCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.description,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, size: 30, color: iconColor),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final bool copyable;

  const _DetailRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.copyable = false,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label,
                style: const TextStyle(color: Colors.grey)),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontWeight:
                    bold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          if (copyable)
            GestureDetector(
              onTap: () {
                Clipboard.setData(ClipboardData(text: value));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(l.qr_copied(label)),
                    duration: const Duration(seconds: 1),
                  ),
                );
              },
              child: const Padding(
                padding: EdgeInsets.only(left: 6),
                child: Icon(Icons.copy, size: 16, color: Colors.blue),
              ),
            ),
        ],
      ),
    );
  }
}
