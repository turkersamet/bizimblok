import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

/// Dekont doğrulama ve yükleme hatası (kullanıcı dostu Türkçe mesaj).
class DekontException implements Exception {
  const DekontException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Doğrulanmış dekont dosya verisi.
class SecilenDekont {
  const SecilenDekont({
    required this.fileName,
    required this.bytes,
    required this.mimeType,
    required this.extension,
  });

  final String fileName;
  final Uint8List bytes;
  final String mimeType;
  final String extension;
}

/// Magic-byte (ilk 16 bayt) tabanlı dekont doğrulayıcı.
/// Uzantı veya MIME başlığına tek başına güvenilmez (`docs/04-rbac-security.md`).
class DekontValidator {
  DekontValidator._();

  static const int maxBoyutByte = 5 * 1024 * 1024; // 5 MB
  static const List<String> izinliUzantilar = <String>[
    'pdf',
    'png',
    'jpg',
    'jpeg',
    'webp',
  ];

  /// İlk baytlara bakarak `(mimeType, uzantı)` döndürür; geçersizse `null`.
  static (String mimeType, String extension)? detectMimeType(Uint8List bytes) {
    if (bytes.length < 4) return null;

    // PDF: %PDF (25 50 44 46)
    if (bytes[0] == 0x25 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x44 &&
        bytes[3] == 0x46) {
      return ('application/pdf', '.pdf');
    }

    // PNG: 89 50 4E 47
    if (bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return ('image/png', '.png');
    }

    // JPEG: FF D8 FF
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      return ('image/jpeg', '.jpg');
    }

    // WEBP: RIFF....WEBP (bytes 0..3 == RIFF, 8..11 == WEBP)
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return ('image/webp', '.webp');
    }

    return null;
  }

  /// Dosya boyutunu ve magic-byte imzasını doğrular.
  static (String mimeType, String extension) validate(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw const DekontException('Seçilen dekont dosyası boş.');
    }
    if (bytes.length > maxBoyutByte) {
      throw const DekontException('Dekont dosyası en fazla 5 MB olabilir.');
    }
    final detected = detectMimeType(bytes);
    if (detected == null) {
      throw const DekontException(
        'Geçersiz dosya içeriği. Yalnızca PDF, PNG, JPEG veya WEBP yükleyin.',
      );
    }
    return detected;
  }
}

/// Firebase Storage dekont seçme ve yükleme servisi.
class DekontUploadService {
  DekontUploadService({FirebaseStorage? storage, FirebaseAuth? auth})
    : _storage = storage,
      _auth = auth;

  final FirebaseStorage? _storage;
  final FirebaseAuth? _auth;
  static const Uuid _uuid = Uuid();

  /// Platformlar arası (Web/Android/iOS) dosya seçer ve magic-byte kontrolü yapar.
  Future<SecilenDekont?> pickDekont() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: DekontValidator.izinliUzantilar,
    );
    if (file == null) return null;

    final bytes = await file.readAsBytes();
    final (mimeType, ext) = DekontValidator.validate(bytes);
    return SecilenDekont(
      fileName: file.name,
      bytes: bytes,
      mimeType: mimeType,
      extension: ext,
    );
  }

  /// Doğrulanmış dekontu `dekontlar/{yapiId}/{uid}/{uuid}{ext}` yoluna yükler.
  Future<String> uploadDekont({
    required String yapiId,
    required SecilenDekont dosya,
  }) async {
    final auth = _auth ?? FirebaseAuth.instance;
    final user = auth.currentUser;
    if (user == null) {
      throw const DekontException('Dekont yüklemek için oturum açmalısınız.');
    }
    // Yüklemeden hemen önce boyutu ve imzayı tekrar doğrula.
    final (mimeType, ext) = DekontValidator.validate(dosya.bytes);
    final path = 'dekontlar/$yapiId/${user.uid}/${_uuid.v4()}$ext';
    final storage = _storage ?? FirebaseStorage.instance;
    try {
      await storage
          .ref(path)
          .putData(
            dosya.bytes,
            SettableMetadata(
              contentType: mimeType,
              customMetadata: <String, String>{
                'yapiId': yapiId,
                'yukleyenUid': user.uid,
              },
            ),
          );
      return path;
    } on FirebaseException catch (e) {
      if (e.code == 'unauthorized' || e.code == 'permission-denied') {
        throw const DekontException(
          'Depolama yükleme izniniz yok. Firebase Storage kurallarını kontrol edin.',
        );
      }
      if (e.code == 'bucket-not-found' || e.code == 'object-not-found') {
        throw const DekontException(
          'Firebase Storage kovası henüz etkinleştirilmemiş.',
        );
      }
      throw DekontException('Dekont yüklenemedi: ${e.message ?? e.code}');
    }
  }
}

final dekontUploadServiceProvider = Provider<DekontUploadService>(
  (ref) => DekontUploadService(),
);
