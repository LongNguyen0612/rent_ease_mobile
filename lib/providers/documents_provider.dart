import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rent_room/models/document.dart';
import 'package:rent_room/providers/auth_provider.dart';

class DocumentsState {
  final List<Document> documents;
  final bool isLoading;
  final String? error;

  const DocumentsState({
    this.documents = const [],
    this.isLoading = false,
    this.error,
  });

  DocumentsState copyWith({
    List<Document>? documents,
    bool? isLoading,
    String? error,
  }) {
    return DocumentsState(
      documents: documents ?? this.documents,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class DocumentsNotifier extends StateNotifier<DocumentsState> {
  final dynamic _api;

  DocumentsNotifier(this._api) : super(const DocumentsState());

  Future<void> loadDocuments() async {
    state = state.copyWith(isLoading: true);
    try {
      final resp = await _api.get<dynamic>('/api/documents');
      final list = (resp.data as List<dynamic>)
          .map((e) => Document.fromJson(e as Map<String, dynamic>))
          .toList();
      state = DocumentsState(documents: list);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to load documents: $e',
      );
    }
  }

  Future<String?> uploadDocument({
    required String documentType,
    required String filePath,
    required String fileName,
    void Function(double)? onProgress,
  }) async {
    try {
      final formData = FormData.fromMap({
        'document_type': documentType,
        'file': await MultipartFile.fromFile(filePath, filename: fileName),
      });
      await _api.postMultipart<dynamic>(
        '/api/documents/upload',
        formData,
        onSendProgress: (sent, total) {
          if (total > 0 && onProgress != null) {
            onProgress(sent / total);
          }
        },
      );
      await loadDocuments();
      return null;
    } catch (e) {
      if (e is DioException && e.response != null) {
        final detail = e.response?.data?['detail'];
        return detail?.toString() ?? 'Upload failed';
      }
      return 'Upload failed: $e';
    }
  }

  Future<String?> getDownloadUrl(String documentId) async {
    try {
      final resp =
          await _api.get<dynamic>('/api/documents/$documentId/download');
      final data = resp.data as Map<String, dynamic>;
      return data['download_url'] as String?;
    } catch (e) {
      return null;
    }
  }
}

final documentsProvider =
    StateNotifierProvider<DocumentsNotifier, DocumentsState>((ref) {
  final api = ref.watch(apiServiceProvider);
  return DocumentsNotifier(api);
});

final landlordTenantDocumentsProvider =
    FutureProvider.family<List<Document>, String>((ref, tenantId) async {
  final api = ref.watch(apiServiceProvider);
  final resp =
      await api.get<dynamic>('/api/landlord/tenants/$tenantId/documents');
  return (resp.data as List<dynamic>)
      .map((e) => Document.fromJson(e as Map<String, dynamic>))
      .toList();
});
