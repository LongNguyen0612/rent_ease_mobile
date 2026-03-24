import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'package:rent_room/models/scan_result.dart';
import 'package:rent_room/providers/auth_provider.dart';
import 'package:rent_room/screens/scan_verify_screen.dart';

class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  final ImagePicker _picker = ImagePicker();

  XFile? _capturedImage;
  String _scanMode = 'single_room';
  bool _isUploading = false;
  String? _error;

  Future<void> _pickImage(ImageSource source) async {
    try {
      final image = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1920,
        maxHeight: 1920,
      );
      if (image != null) {
        setState(() {
          _capturedImage = image;
          _error = null;
        });
      }
    } catch (e) {
      final l = AppLocalizations.of(context)!;
      setState(() {
        _error = l.scan_pickError(e.toString());
      });
    }
  }

  Future<void> _uploadAndExtract() async {
    if (_capturedImage == null) return;

    setState(() {
      _isUploading = true;
      _error = null;
    });

    try {
      final api = ref.read(apiServiceProvider);
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          _capturedImage!.path,
          filename: 'scan_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ),
        'mode': _scanMode,
      });

      final response = await api.postMultipart<dynamic>(
        '/api/scan/extract',
        formData,
      );

      if (!mounted) return;

      final data = response.data as Map<String, dynamic>;
      final result = ScanExtractResult.fromJson(data, _scanMode);

      setState(() {
        _isUploading = false;
      });

      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => ScanVerifyScreen(result: result),
          ),
        );
      }
    } on DioException catch (e) {
      final data = e.response?.data;
      String errorMsg;
      if (data is Map && data.containsKey('detail')) {
        errorMsg = data['detail'].toString();
      } else {
        final l = AppLocalizations.of(context)!;
        errorMsg = l.scan_uploadFailed;
      }
      if (mounted) {
        setState(() {
          _isUploading = false;
          _error = errorMsg;
        });
      }
    } catch (e) {
      if (mounted) {
        final l = AppLocalizations.of(context)!;
        setState(() {
          _isUploading = false;
          _error = l.scan_unexpectedError;
        });
      }
    }
  }

  void _retake() {
    setState(() {
      _capturedImage = null;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.scan_title),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildModeSelector(),
            const SizedBox(height: 16),
            Expanded(child: _buildMainContent()),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: const TextStyle(color: Colors.red),
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 16),
            _buildBottomActions(),
          ],
        ),
      ),
    );
  }

  Widget _buildModeSelector() {
    final l = AppLocalizations.of(context)!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l.scan_mode,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(
                  value: 'single_room',
                  label: Text(l.scan_singleRoom),
                  icon: const Icon(Icons.sensor_door),
                ),
                ButtonSegment(
                  value: 'full_page',
                  label: Text(l.scan_fullPage),
                  icon: const Icon(Icons.grid_view),
                ),
              ],
              selected: {_scanMode},
              onSelectionChanged: _isUploading
                  ? null
                  : (selection) {
                      setState(() {
                        _scanMode = selection.first;
                      });
                    },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainContent() {
    final l = AppLocalizations.of(context)!;
    if (_capturedImage != null) {
      return Column(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(
                File(_capturedImage!.path),
                fit: BoxFit.contain,
                width: double.infinity,
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _isUploading ? null : _retake,
            icon: const Icon(Icons.refresh),
            label: Text(l.scan_retake),
          ),
        ],
      );
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.camera_alt,
          size: 80,
          color: Colors.grey.shade400,
        ),
        const SizedBox(height: 16),
        Text(
          l.scan_instructions,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.grey, fontSize: 16),
        ),
        const SizedBox(height: 32),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () => _pickImage(ImageSource.camera),
                icon: const Icon(Icons.camera_alt),
                label: Text(l.scan_camera),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pickImage(ImageSource.gallery),
                icon: const Icon(Icons.photo_library),
                label: Text(l.scan_gallery),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBottomActions() {
    final l = AppLocalizations.of(context)!;
    if (_capturedImage == null) return const SizedBox.shrink();

    if (_isUploading) {
      return Column(
        children: [
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
          Text(
            l.scan_uploading,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey),
          ),
        ],
      );
    }

    return ElevatedButton.icon(
      onPressed: _uploadAndExtract,
      icon: const Icon(Icons.cloud_upload),
      label: Text(l.scan_uploadExtract),
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 14),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Theme.of(context).colorScheme.onPrimary,
      ),
    );
  }
}
