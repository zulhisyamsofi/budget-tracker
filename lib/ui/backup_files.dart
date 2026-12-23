import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

/// The phone's own file screens, replaceable in tests.
class BackupFiles {
  const BackupFiles();

  /// Null when the person cancels.
  Future<String?> read() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
      withData: true,
    );
    if (result == null) return null;
    final bytes = result.files.single.bytes;
    if (bytes == null || bytes.length > 50 * 1024 * 1024) {
      throw const FormatException('This file could not be read.');
    }
    return utf8.decode(bytes);
  }

  /// False when the person cancels.
  Future<bool> write(String name, String text) async {
    final path = await FilePicker.platform.saveFile(
      fileName: name,
      type: FileType.custom,
      allowedExtensions: ['json'],
      bytes: Uint8List.fromList(utf8.encode(text)),
    );
    // The browser downloads the file and never gives a path back.
    return kIsWeb || path != null;
  }
}
