import 'dart:io';
import 'dart:typed_data';

/// Pure-Dart MPEG Audio (MP3) duration reader that inspects actual ID3v2/ID3v1
/// tags, Xing/Info VBR headers, and MPEG Layer I/II/III frame headers from raw
/// `.mp3` file bytes to determine exact recording duration without external tools.
class Mp3DurationReader {
  Mp3DurationReader._();

  static const List<int> _mpeg1Layer3Bitrates = [
    0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 0,
  ];
  static const List<int> _mpeg2Layer3Bitrates = [
    0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160, 0,
  ];
  static const List<int> _mpeg1Layer2Bitrates = [
    0, 32, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 384, 0,
  ];
  static const List<int> _mpeg1Layer1Bitrates = [
    0, 32, 64, 96, 128, 160, 192, 224, 256, 288, 320, 352, 384, 416, 448, 0,
  ];
  static const List<int> _mpeg2Layer1Bitrates = [
    0, 32, 48, 56, 64, 80, 96, 112, 128, 144, 160, 176, 192, 224, 256, 0,
  ];

  static const Map<int, List<int>> _sampleRates = {
    3: [44100, 48000, 32000], // MPEG 1
    2: [22050, 24000, 16000], // MPEG 2
    0: [11025, 12000, 8000], // MPEG 2.5
  };

  /// Reads an `.mp3` file from disk and parses its exact audio duration.
  static Duration? readDurationFromFile(String filePath) {
    final file = File(filePath);
    if (!file.existsSync()) return null;
    return parseDurationFromBytes(file.readAsBytesSync());
  }

  /// Parses the exact playback [Duration] from raw `.mp3` [bytes].
  static Duration? parseDurationFromBytes(Uint8List bytes) {
    if (bytes.length < 4) return null;

    var offset = 0;
    var end = bytes.length;

    // Skip leading ID3v2 tag(s) if present.
    while (offset + 10 <= end &&
        bytes[offset] == 0x49 && // 'I'
        bytes[offset + 1] == 0x44 && // 'D'
        bytes[offset + 2] == 0x33) {
      // '3'
      final flags = bytes[offset + 5];
      final hasFooter = (flags & 0x10) != 0;
      final tagSize = ((bytes[offset + 6] & 0x7F) << 21) |
          ((bytes[offset + 7] & 0x7F) << 14) |
          ((bytes[offset + 8] & 0x7F) << 7) |
          (bytes[offset + 9] & 0x7F);
      offset += 10 + tagSize + (hasFooter ? 10 : 0);
    }

    // Trim trailing 128-byte ID3v1 tag if present.
    if (end - offset >= 128 &&
        bytes[end - 128] == 0x54 && // 'T'
        bytes[end - 127] == 0x41 && // 'A'
        bytes[end - 126] == 0x47) {
      // 'G'
      end -= 128;
    }

    var totalSeconds = 0.0;
    var validFrames = 0;

    while (offset + 4 <= end) {
      final frame = _parseFrameHeader(bytes, offset);
      if (frame == null || offset + frame.frameLength > end) {
        offset++;
        continue;
      }

      // On the first candidate sync, confirm the next frame also starts on a
      // valid sync boundary (or reaches end of stream) to avoid false syncs.
      if (validFrames == 0 && offset + frame.frameLength + 4 <= end) {
        final next = _parseFrameHeader(bytes, offset + frame.frameLength);
        if (next == null) {
          offset++;
          continue;
        }
      }

      // Check for Xing / Info header inside the very first valid frame.
      if (validFrames == 0) {
        final xingFrames = _readXingFrameCount(bytes, offset, frame);
        if (xingFrames != null && xingFrames > 0) {
          final micros =
              ((xingFrames * frame.samplesPerFrame * 1000000.0) /
                      frame.sampleRate)
                  .round();
          return Duration(microseconds: micros);
        }
      }

      totalSeconds += frame.samplesPerFrame / frame.sampleRate;
      validFrames++;
      offset += frame.frameLength;
    }

    if (validFrames == 0 || totalSeconds <= 0) return null;
    return Duration(microseconds: (totalSeconds * 1000000.0).round());
  }

  static _Mp3FrameInfo? _parseFrameHeader(Uint8List bytes, int offset) {
    final b0 = bytes[offset];
    final b1 = bytes[offset + 1];
    final b2 = bytes[offset + 2];
    final b3 = bytes[offset + 3];

    if (b0 != 0xFF || (b1 & 0xE0) != 0xE0) return null;

    final versionBits = (b1 >> 3) & 0x03;
    final layerBits = (b1 >> 1) & 0x03;
    final bitrateIdx = (b2 >> 4) & 0x0F;
    final sampleRateIdx = (b2 >> 2) & 0x03;
    final padding = (b2 >> 1) & 0x01;
    final channelMode = (b3 >> 6) & 0x03;

    if (versionBits == 1 ||
        layerBits == 0 ||
        bitrateIdx == 0 ||
        bitrateIdx == 15 ||
        sampleRateIdx == 3) {
      return null;
    }

    final rates = _sampleRates[versionBits];
    if (rates == null) return null;
    final sampleRate = rates[sampleRateIdx];

    final isMpeg1 = versionBits == 3;
    final int bitrateKbps;
    final int samplesPerFrame;

    switch (layerBits) {
      case 1: // Layer III
        bitrateKbps = isMpeg1
            ? _mpeg1Layer3Bitrates[bitrateIdx]
            : _mpeg2Layer3Bitrates[bitrateIdx];
        samplesPerFrame = isMpeg1 ? 1152 : 576;
        break;
      case 2: // Layer II
        bitrateKbps = isMpeg1
            ? _mpeg1Layer2Bitrates[bitrateIdx]
            : _mpeg2Layer3Bitrates[bitrateIdx];
        samplesPerFrame = 1152;
        break;
      case 3: // Layer I
        bitrateKbps = isMpeg1
            ? _mpeg1Layer1Bitrates[bitrateIdx]
            : _mpeg2Layer1Bitrates[bitrateIdx];
        samplesPerFrame = 384;
        break;
      default:
        return null;
    }

    if (bitrateKbps <= 0) return null;
    final bitrateBps = bitrateKbps * 1000;
    final int frameLength = layerBits == 3
        ? (((12 * bitrateBps) ~/ sampleRate) + padding) * 4
        : (((samplesPerFrame ~/ 8) * bitrateBps) ~/ sampleRate) + padding;

    if (frameLength < 4) return null;

    return _Mp3FrameInfo(
      isMpeg1: isMpeg1,
      isMono: channelMode == 3,
      sampleRate: sampleRate,
      samplesPerFrame: samplesPerFrame,
      frameLength: frameLength,
    );
  }

  static int? _readXingFrameCount(
    Uint8List bytes,
    int frameStart,
    _Mp3FrameInfo frame,
  ) {
    final sideInfoSize = frame.isMpeg1
        ? (frame.isMono ? 17 : 32)
        : (frame.isMono ? 9 : 17);
    final tagOffset = frameStart + 4 + sideInfoSize;
    if (tagOffset + 12 > bytes.length) return null;

    final isXing = bytes[tagOffset] == 0x58 && // 'X'
        bytes[tagOffset + 1] == 0x69 && // 'i'
        bytes[tagOffset + 2] == 0x6E && // 'n'
        bytes[tagOffset + 3] == 0x67; // 'g'
    final isInfo = bytes[tagOffset] == 0x49 && // 'I'
        bytes[tagOffset + 1] == 0x6E && // 'n'
        bytes[tagOffset + 2] == 0x66 && // 'f'
        bytes[tagOffset + 3] == 0x6F; // 'o'

    if (!isXing && !isInfo) return null;

    final flags = (bytes[tagOffset + 4] << 24) |
        (bytes[tagOffset + 5] << 16) |
        (bytes[tagOffset + 6] << 8) |
        bytes[tagOffset + 7];
    if ((flags & 0x01) == 0) return null;

    return (bytes[tagOffset + 8] << 24) |
        (bytes[tagOffset + 9] << 16) |
        (bytes[tagOffset + 10] << 8) |
        bytes[tagOffset + 11];
  }
}

class _Mp3FrameInfo {
  final bool isMpeg1;
  final bool isMono;
  final int sampleRate;
  final int samplesPerFrame;
  final int frameLength;

  const _Mp3FrameInfo({
    required this.isMpeg1,
    required this.isMono,
    required this.sampleRate,
    required this.samplesPerFrame,
    required this.frameLength,
  });
}
