class Attachment {
  const Attachment({
    required this.id,
    required this.itemId,
    required this.fileName,
    required this.fileUri,
    required this.fileType,
    required this.fileSize,
    required this.createdAt,
  });

  final String id;
  final String itemId;
  final String fileName;
  final String fileUri;
  final String fileType;
  final int? fileSize;
  final DateTime createdAt;

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'itemId': itemId,
      'fileName': fileName,
      'fileUri': fileUri,
      'fileType': fileType,
      'fileSize': fileSize,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory Attachment.fromMap(Map<String, Object?> map) {
    return Attachment(
      id: map['id'] as String,
      itemId: map['itemId'] as String,
      fileName: map['fileName'] as String,
      fileUri: map['fileUri'] as String,
      fileType: map['fileType'] as String,
      fileSize: map['fileSize'] as int?,
      createdAt: DateTime.parse(map['createdAt'] as String),
    );
  }

  Map<String, Object?> toJson() => toMap();

  factory Attachment.fromJson(Map<String, Object?> json) {
    return Attachment.fromMap(json);
  }
}
