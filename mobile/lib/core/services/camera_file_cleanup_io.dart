import 'dart:io';

Future<void> deleteCameraFile(String path) async {
  try {
    final file = File(path);
    if (await file.exists()) await file.delete();
  } on FileSystemException {
    // Temporary camera files are cleaned up by the operating system if needed.
  }
}
