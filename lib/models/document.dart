class Document {
  final String id;
  final String tenantId;
  final String documentType;
  final String fileUrl;
  final String originalFilename;
  final String uploadedAt;

  Document({
    required this.id,
    required this.tenantId,
    required this.documentType,
    required this.fileUrl,
    required this.originalFilename,
    required this.uploadedAt,
  });

  factory Document.fromJson(Map<String, dynamic> json) => Document(
        id: json['id'] as String,
        tenantId: json['tenant_id'] as String,
        documentType: json['document_type'] as String,
        fileUrl: json['file_url'] as String,
        originalFilename: json['original_filename'] as String,
        uploadedAt: json['uploaded_at'] as String,
      );

  static String typeLabel(String type) {
    switch (type) {
      case 'cccd_front':
        return 'CCCD Front';
      case 'cccd_back':
        return 'CCCD Back';
      case 'temporary_residence':
        return 'Temporary Residence';
      case 'temporary_absence':
        return 'Temporary Absence';
      case 'rental_contract':
        return 'Rental Contract';
      default:
        return type;
    }
  }

  static const List<String> allTypes = [
    'cccd_front',
    'cccd_back',
    'temporary_residence',
    'temporary_absence',
    'rental_contract',
  ];
}
