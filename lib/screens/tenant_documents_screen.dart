import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:rent_room/models/document.dart';
import 'package:rent_room/providers/documents_provider.dart';

class TenantDocumentsScreen extends ConsumerWidget {
  final String tenantId;
  final String? tenantName;

  const TenantDocumentsScreen({
    super.key,
    required this.tenantId,
    this.tenantName,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context)!;
    final docsAsync = ref.watch(landlordTenantDocumentsProvider(tenantId));

    return Scaffold(
      appBar: AppBar(
        title: Text(l.tenantDocs_title(tenantName ?? "Tenant")),
      ),
      body: docsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.tenantDocs_error(e.toString()), style: const TextStyle(color: Colors.red)),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () =>
                    ref.invalidate(landlordTenantDocumentsProvider(tenantId)),
                child: Text(l.roomBills_retry),
              ),
            ],
          ),
        ),
        data: (docs) {
          if (docs.isEmpty) {
            return Center(
              child: Text(
                l.tenantDocs_noDocuments,
                style: const TextStyle(color: Colors.grey),
              ),
            );
          }

          // Group by type
          final Map<String, List<Document>> byType = {};
          for (final doc in docs) {
            byType.putIfAbsent(doc.documentType, () => []).add(doc);
          }

          return ListView(
            padding: const EdgeInsets.all(12),
            children: Document.allTypes
                .where((t) => byType.containsKey(t))
                .map((type) {
              final typeDocs = byType[type]!;
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        Document.typeLabel(type),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const Divider(height: 16),
                      ...typeDocs.map(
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
                          onTap: () => _openDocument(context, ref, doc),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }

  Future<void> _openDocument(
      BuildContext context, WidgetRef ref, Document doc) async {
    final l = AppLocalizations.of(context)!;
    final api = ref.read(documentsProvider.notifier);
    final url = await api.getDownloadUrl(doc.id);
    if (url == null) {
      if (context.mounted) {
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
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.docs_cannotOpen)),
        );
      }
    }
  }
}
