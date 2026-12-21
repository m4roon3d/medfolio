import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// Returns true when the file was saved.
Future<bool> saveTextFile(String name, String text) async {
  final uri = await FilePicker.saveFile(
    dialogTitle: 'Save medfolio backup',
    fileName: name,
    mimeType: 'application/json',
    bytes: Uint8List.fromList(utf8.encode(text)),
  );
  return uri != null;
}
