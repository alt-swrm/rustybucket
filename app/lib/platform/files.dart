import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// File dialogs for backups. Behind an interface so integration tests (which
/// can't drive native dialogs) can substitute a temp-directory version.
abstract class BackupFiles {
  /// Lets the user save [bytes]; false if cancelled.
  Future<bool> save(String fileName, Uint8List bytes);

  /// Lets the user pick a backup file; returns a readable local path.
  Future<String?> pick();

  /// Scratch space for temporary (encrypted) files.
  Future<String> workDir();
}

class PlatformBackupFiles implements BackupFiles {
  const PlatformBackupFiles();

  @override
  Future<bool> save(String fileName, Uint8List bytes) async =>
      await FilePicker.saveFile(fileName: fileName, bytes: bytes) != null;

  @override
  Future<String?> pick() async {
    // Any type: Android's picker doesn't know the .rbbak extension.
    final files = await FilePicker.pickFiles();
    return files.isEmpty ? null : files.first.path;
  }

  @override
  Future<String> workDir() async => (await getTemporaryDirectory()).path;
}

final backupFilesProvider = Provider<BackupFiles>(
  (ref) => const PlatformBackupFiles(),
);

/// Removes a temporary file, ignoring errors.
void deleteQuietly(String path) {
  try {
    File(path).deleteSync();
  } catch (_) {}
}
