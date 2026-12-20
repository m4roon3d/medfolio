import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// Returns true when the file was saved.
Future<bool> saveTextFile(String name, String text) async {
  final path = await FilePicker.platform.saveFile(
    dialogTitle: 'Save medfolio backup',
    fileName: name,
    type: FileType.custom,
    allowedExtensions: ['json'],
    bytes: Uint8List.fromList(utf8.encode(text)),
  );
  return path != null;
}
