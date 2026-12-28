import 'dart:typed_data';

import 'intl_messages_base.dart';

/// A compression algorithm for the documents that [IntlMessages] keeps in
/// memory. See [IntlMessages.compressor].
///
/// Example, with `package:archive`:
///
/// ```dart
/// IntlMessages.compressor = IntlCompressor(
///   compress: (bytes) => const GZipEncoder().encodeBytes(bytes, level: 4),
///   decompress: (bytes) => const GZipDecoder().decodeBytes(bytes),
/// );
/// ```
class IntlCompressor {
  /// Compresses `bytes`.
  final List<int> Function(Uint8List bytes) compress;

  /// Restores the original bytes from the result of [compress]. Synchronous,
  /// as it's called when a message is built.
  final List<int> Function(Uint8List bytes) decompress;

  const IntlCompressor({required this.compress, required this.decompress});
}
