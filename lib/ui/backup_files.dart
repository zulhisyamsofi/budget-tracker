import 'dart:convert';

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

  /// The exported files of another app. Null when the person cancels.
  Future<List<Uint8List>?> readTables() async {
    // Any type, because phones disagree on what a CSV file is, and would grey
    // it out. What is in it decides.
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      allowMultiple: true,
      withData: true,
    );
    return result == null || result.files.isEmpty
        ? null
        : [for (final file in result.files) file.bytes!];
  }

  /// A picture from the phone. Null when the person cancels.
  Future<Uint8List?> readPicture() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );
    return result?.files.single.bytes!;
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
