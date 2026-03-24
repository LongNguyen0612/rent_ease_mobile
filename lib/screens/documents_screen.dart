import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:rent_room/models/document.dart';
import 'package:rent_room/providers/documents_provider.dart';

class DocumentsScreen extends ConsumerStatefulWidget {
  const DocumentsScreen({super.key});

  @override
  ConsumerState<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends ConsumerState<DocumentsScreen> {
  String? _uploadingType;
  double _uploadProgress = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(
        () => ref.read(documentsProvider.notifier).loadDocuments());
  }

  Future<void> _pickAndUpload(String documentType) async {
    final choice = await _showUploadChoice(documentType);
    if (choice == null || !mounted) return;

    String? filePath;
    String? fileName;

    if (choice == 'camera') {
      final picker = ImagePicker();
      final xFile = await picker.pickImage(source: ImageSource.camera);
      if (xFile == null) return;
      filePath = xFile.path;
      fileName = xFile.name;
    } else if (choice == 'gallery') {
      final picker = ImagePicker();
      final xFile = await picker.pickImage(source: ImageSource.gallery);
      if (xFile == null) return;
      filePath = xFile.path;
      fileName = xFile.name;
    } else if (choice == 'pdf') {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      if (file.path == null) return;
      filePath = file.path!;
      fileName = file.name;
    }

    if (filePath == null || fileName == null) return;
    if (!mounted) return;

    setState(() {
      _uploadingType = documentType;
      _uploadProgress = 0;
    });

    final error = await ref.read(documentsProvider.notifier).uploadDocument(
          documentType: documentType,
          filePath: filePath,
          fileName: fileName,
          onProgress: (progress) {
            if (mounted) {
              setState(() => _uploadProgress = progress);
            }
          },
        );

    if (!mounted) return;
    setState(() => _uploadingType = null);

    final l = AppLocalizations.of(context)!;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: Colors.red),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.docs_uploaded)),
      );
    }
  }

  Future<String?> _showUploadChoice(String documentType) async {
    final l = AppLocalizations.of(context)!;
    return showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Text(
              l.docs_uploadType(Document.typeLabel(documentType)),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: Text(l.docs_takePhoto),
              onTap: () => Navigator.of(ctx).pop('camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: Text(l.docs_chooseGallery),
              onTap: () => Navigator.of(ctx).pop('gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf),
              title: Text(l.docs_choosePdf),
              onTap: () => Navigator.of(ctx).pop('pdf'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _openDocument(Document doc) async {
    final l = AppLocalizations.of(context)!;
    final url =
        await ref.read(documentsProvider.notifier).getDownloadUrl(doc.id);
    if (url == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(l.docs_failedUrl),
              backgroundColor: Colors.red),
        );
      }
      return;
    }
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.docs_cannotOpen)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final state = ref.watch(documentsProvider);

    // Group documents by type
    final Map<String, List<Document>> byType = {};
    for (final doc in state.documents) {
      byType.putIfAbsent(doc.documentType, () => []).add(doc);
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(documentsProvider.notifier).loadDocuments(),
      child: state.isLoading && state.documents.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                if (_uploadingType != null) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.docs_uploading(Document.typeLabel(_uploadingType!)),
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(value: _uploadProgress),
                      ],
                    ),
                  ),
                ],
                ...Document.allTypes.map((type) {
                  final docs = byType[type] ?? [];
                  return _DocumentTypeSection(
                    documentType: type,
                    documents: docs,
                    isUploading: _uploadingType == type,
                    onUpload: () => _pickAndUpload(type),
                    onTapDocument: _openDocument,
                  );
                }),
              ],
            ),
    );
  }
}

class _DocumentTypeSection extends StatelessWidget {
  final String documentType;
  final List<Document> documents;
  final bool isUploading;
  final VoidCallback onUpload;
  final void Function(Document) onTapDocument;

  const _DocumentTypeSection({
    required this.documentType,
    required this.documents,
    required this.isUploading,
    required this.onUpload,
    required this.onTapDocument,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  Document.typeLabel(documentType),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                TextButton.icon(
                  onPressed: isUploading ? null : onUpload,
                  icon: const Icon(Icons.upload_file, size: 18),
                  label: Text(l.docs_upload),
                ),
              ],
            ),
            if (documents.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 8),
                child: Text(
                  l.docs_noDocuments,
                  style: const TextStyle(color: Colors.grey, fontSize: 13),
                ),
              )
            else ...[
              const Divider(height: 16),
              ...documents.map(
                (doc) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: Icon(
                    doc.originalFilename.toLowerCase().endsWith('.pdf')
                        ? Icons.picture_as_pdf
                        : Icons.image,
                    color: Colors.blueGrey,
                  ),
                  title: Text(
                    doc.originalFilename,
                    style: const TextStyle(fontSize: 13),
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    doc.uploadedAt.substring(0, 10),
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: const Icon(Icons.open_in_new, size: 16),
                  onTap: () => onTapDocument(doc),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
