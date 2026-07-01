import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

Future<String?> saveFile(List<int> bytes, String fileName, {String? subDir}) async {
  try {
    // 1. Handle Permissions Professionally
    if (Platform.isAndroid) {
      // Check current SDK version via Platform.version or similar is not reliable in pure dart:io, 
      // but permission_handler handles it.
      var status = await Permission.storage.status;
      if (!status.isGranted) {
        status = await Permission.storage.request();
      }
      
      // For Android 11+ (API 30+), we might need manageExternalStorage for root access,
      // but for Documents subfolder, storage permission is usually enough if handled via MediaStore or just Path.
      if (!status.isGranted) {
        // Fallback for newer Android versions
        await Permission.manageExternalStorage.request();
      }
    } else if (Platform.isIOS) {
      var status = await Permission.photosAddOnly.status;
      if (!status.isGranted) {
        await Permission.photosAddOnly.request();
      }
    }

    // 2. Resolve Public Directory
    Directory? baseDir;
    if (Platform.isAndroid) {
      // getExternalStorageDirectory() returns /storage/emulated/0/Android/data/com.package/files
      // We want /storage/emulated/0/Documents
      final externalDir = await getExternalStorageDirectory();
      if (externalDir != null) {
        // Simple logic to find the root of emulated storage
        final pathSplit = externalDir.path.split('/Android/data/');
        if (pathSplit.isNotEmpty) {
           baseDir = Directory("${pathSplit[0]}/Documents");
        }
      }
    } else if (Platform.isIOS) {
      baseDir = await getApplicationDocumentsDirectory();
    } else {
      baseDir = await getDownloadsDirectory() ?? await getApplicationDocumentsDirectory();
    }

    if (baseDir == null) return null;

    // 3. Create Sub-directories
    String finalPath = baseDir.path;
    if (subDir != null) {
      finalPath = "$finalPath/$subDir";
    }
    
    final targetDir = Directory(finalPath);
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }

    // 4. Save the file
    final file = File("$finalPath/$fileName");
    await file.writeAsBytes(bytes);
    
    print("File saved to: ${file.path}");
    return file.path;
  } catch (e) {
    print("Error saving file: $e");
    return null;
  }
}
