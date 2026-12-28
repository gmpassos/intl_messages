import 'dart:convert';
import 'dart:typed_data';

import 'intl_compressor.dart';

/// A text kept compressed in memory: its UTF-8 bytes compressed by the
/// [compressor] or, by default, in the `LZ4` block format (without the end of
/// block restrictions, as only [text] reads it).
///
/// Used for the source of the messages of the locales that aren't in use. The
/// default is an algorithm in Dart, as it needs to be synchronous (a message
/// is built synchronously) and to run in all the platforms: `dart:io` isn't
/// available in the browser, and the browser's `CompressionStream` is
/// asynchronous.
class CompressedText {
  /// Texts shorter than this are kept as they are.
  static const int minimumLength = 1024;

  /// The algorithm for the next texts, or `null` for the default one. See
  /// `IntlMessages.compressor`.
  static IntlCompressor? compressor;

  /// The algorithm that compressed this text (`null`: the default one). Not
  /// [compressor], that can change later.
  final IntlCompressor? _compressor;

  /// The text, if not compressed.
  final String? _plain;

  final Uint8List? _compressed;

  /// The length of the UTF-8 bytes of the text (`0` if not compressed).
  final int _bytesLength;

  CompressedText._plainText(String this._plain)
    : _compressed = null,
      _bytesLength = 0,
      _compressor = null;

  CompressedText._(
    Uint8List this._compressed,
    this._bytesLength,
    this._compressor,
  ) : _plain = null;

  factory CompressedText(String text) {
    // The UTF-8 decoder removes an initial BOM: it wouldn't be the same text.
    if (text.length < minimumLength || text.startsWith('\uFEFF')) {
      return CompressedText._plainText(text);
    }

    var bytes = utf8.encode(text);
    var compressor = CompressedText.compressor;

    var compressed = compressor == null
        ? _compress(bytes)
        // A copy: it can be a view of a larger buffer, that would be kept.
        : Uint8List.fromList(compressor.compress(bytes));

    return compressed.length < bytes.length
        ? CompressedText._(compressed, bytes.length, compressor)
        : CompressedText._plainText(text);
  }

  bool get isCompressed => _compressed != null;

  /// The length of the compressed bytes, or `null` if not compressed.
  int? get compressedLength => _compressed?.length;

  /// The original text, decompressed at each call.
  String get text {
    var plain = _plain;
    if (plain != null) return plain;

    var compressed = _compressed!;
    return utf8.decode(
      _compressor?.decompress(compressed) ??
          _decompress(compressed, _bytesLength),
    );
  }

  static const int _minimumMatch = 4;
  static const int _maximumOffset = 0xFFFF;
  static const int _hashBits = 14;

  /// Encodes [input] as a list of sequences: a token (4 bits for the length of
  /// the literals, 4 bits for the length of the match), the literals, and the
  /// offset of the match (a copy of the previous bytes). The last sequence
  /// only has literals.
  static Uint8List _compress(Uint8List input) {
    final length = input.length;
    // The worst case is all literals (1 extra byte for each 255):
    final output = Uint8List(length + (length ~/ 255) + 16);
    var out = 0;

    void writeLength(int remaining) {
      while (remaining >= 255) {
        output[out++] = 255;
        remaining -= 255;
      }
      output[out++] = remaining;
    }

    void writeLiterals(int start, int end, int matchToken) {
      final literals = end - start;
      output[out++] = ((literals < 15 ? literals : 15) << 4) | matchToken;
      if (literals >= 15) writeLength(literals - 15);
      output.setRange(out, out + literals, input, start);
      out += literals;
    }

    // Hash of 4 bytes -> its last position + 1 (`0`: none).
    final positions = Int32List(1 << _hashBits);

    var literalsStart = 0;
    var i = 0;

    while (i + _minimumMatch <= length) {
      final b0 = input[i];
      final b1 = input[i + 1];
      final b2 = input[i + 2];
      final b3 = input[i + 3];

      // The product fits in 53 bits (the integers of JavaScript):
      final value = b0 | (b1 << 8) | (b2 << 16) | (b3 << 24);
      final hash = ((value * 40503) >>> 14) & ((1 << _hashBits) - 1);

      final match = positions[hash] - 1;
      positions[hash] = i + 1;

      if (match < 0 ||
          i - match > _maximumOffset ||
          input[match] != b0 ||
          input[match + 1] != b1 ||
          input[match + 2] != b2 ||
          input[match + 3] != b3) {
        ++i;
        continue;
      }

      var matchLength = _minimumMatch;
      while (i + matchLength < length &&
          input[match + matchLength] == input[i + matchLength]) {
        ++matchLength;
      }

      final extraLength = matchLength - _minimumMatch;
      writeLiterals(literalsStart, i, extraLength < 15 ? extraLength : 15);

      final offset = i - match;
      output[out++] = offset & 0xFF;
      output[out++] = offset >> 8;
      if (extraLength >= 15) writeLength(extraLength - 15);

      i += matchLength;
      literalsStart = i;
    }

    if (literalsStart < length) {
      writeLiterals(literalsStart, length, 0);
    }

    // A copy, to not keep the larger buffer in memory:
    return output.sublist(0, out);
  }

  static Uint8List _decompress(Uint8List input, int outputLength) {
    final output = Uint8List(outputLength);
    var i = 0;
    var out = 0;

    int readLength(int length) {
      if (length < 15) return length;
      int b;
      do {
        b = input[i++];
        length += b;
      } while (b == 255);
      return length;
    }

    while (out < outputLength) {
      final token = input[i++];

      final literals = readLength(token >> 4);
      output.setRange(out, out + literals, input, i);
      i += literals;
      out += literals;

      if (out >= outputLength) break;

      var match = out - (input[i] | (input[i + 1] << 8));
      i += 2;

      // One by one: a match can overlap the bytes that it's writing.
      final matchEnd = out + readLength(token & 0x0F) + _minimumMatch;
      while (out < matchEnd) {
        output[out++] = output[match++];
      }
    }

    return output;
  }
}
