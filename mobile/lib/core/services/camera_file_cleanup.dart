import 'camera_file_cleanup_stub.dart'
    if (dart.library.io) 'camera_file_cleanup_io.dart' as platform;

Future<void> deleteCameraFile(String path) => platform.deleteCameraFile(path);
