import 'package:flutter/services.dart';

class PickedLutDocument {
  const PickedLutDocument({
    required this.displayName,
    required this.uri,
    required this.content,
    required this.sizeBytes,
  });

  final String displayName;
  final String uri;
  final String content;
  final int sizeBytes;
}

class LutPickerException implements Exception {
  const LutPickerException(this.message, {this.code});
  final String message;
  final String? code;

  @override
  String toString() => message;
}

abstract interface class LutFilePicker {
  Future<PickedLutDocument?> pickCubeFile();
  Future<PickedLutDocument> readPathOrUri(String pathOrUri);
}

class MethodChannelLutFilePicker implements LutFilePicker {
  static const MethodChannel _channel =
      MethodChannel('com.creatorlens.app/document_picker');

  @override
  Future<PickedLutDocument?> pickCubeFile() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'pickCubeDocument',
      );
      if (raw == null) return null;
      return _fromMap(raw);
    } on PlatformException catch (e) {
      throw LutPickerException(
        e.message ?? 'Unable to open the selected color preset file.',
        code: e.code,
      );
    }
  }

  @override
  Future<PickedLutDocument> readPathOrUri(String pathOrUri) async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'readPathOrUri',
        {'path': pathOrUri},
      );
      if (raw == null) {
        throw const LutPickerException('Unable to read this color preset file.');
      }
      return _fromMap(raw);
    } on PlatformException catch (e) {
      throw LutPickerException(
        e.message ?? 'Unable to read this color preset file.',
        code: e.code,
      );
    }
  }

  PickedLutDocument _fromMap(Map<String, dynamic> map) {
    final displayName = map['displayName'] as String? ?? 'custom.cube';
    final uri = map['uri'] as String? ?? '';
    final content = map['content'] as String? ?? '';
    final sizeBytes = (map['sizeBytes'] as num?)?.toInt() ?? content.length;
    return PickedLutDocument(
      displayName: displayName,
      uri: uri,
      content: content,
      sizeBytes: sizeBytes,
    );
  }
}
