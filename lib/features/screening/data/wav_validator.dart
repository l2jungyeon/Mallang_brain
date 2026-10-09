import 'dart:typed_data';

import '../domain/audio_input.dart';

/// Inspects RIFF structure and PCM metadata; no transcription/speech scoring.
VerifiedAudioFile inspectDemoWav(Uint8List bytes, AudioProtocol protocol) {
  Never invalid() => throw const FormatException('Invalid local WAV');
  if (bytes.length < 44 || bytes.length > 10 * 1024 * 1024) invalid();
  final data = ByteData.sublistView(bytes);
  String tag(int offset) =>
      String.fromCharCodes(bytes.sublist(offset, offset + 4));
  if (tag(0) != 'RIFF' ||
      tag(8) != 'WAVE' ||
      data.getUint32(4, Endian.little) + 8 != bytes.length) {
    invalid();
  }
  int? rate, channels, alignment, byteRate;
  int? samples;
  var offset = 12;
  while (offset + 8 <= bytes.length) {
    final id = tag(offset);
    final length = data.getUint32(offset + 4, Endian.little);
    final body = offset + 8;
    if (body + length > bytes.length) invalid();
    if (id == 'fmt ') {
      if (rate != null ||
          length < 16 ||
          data.getUint16(body, Endian.little) != 1 ||
          data.getUint16(body + 14, Endian.little) != 16) {
        invalid();
      }
      channels = data.getUint16(body + 2, Endian.little);
      rate = data.getUint32(body + 4, Endian.little);
      byteRate = data.getUint32(body + 8, Endian.little);
      alignment = data.getUint16(body + 12, Endian.little);
    } else if (id == 'data') {
      if (samples != null || length == 0) invalid();
      samples = length;
    }
    offset = body + length + length % 2;
  }
  if (offset != bytes.length ||
      rate != protocol.sampleRateHz ||
      channels != protocol.channels ||
      alignment != channels! * 2 ||
      byteRate != rate! * alignment! ||
      samples == null ||
      samples % alignment != 0) {
    invalid();
  }
  final durationMs = samples * 1000 ~/ byteRate!;
  if (durationMs <= 0 || durationMs > protocol.maximumMs + 2000) invalid();
  return VerifiedAudioFile(
    bytes.length,
    AudioFacts(
      codec: 'pcm_s16le',
      container: 'wav',
      sampleRateHz: rate,
      channels: channels,
      durationMs: durationMs,
      verification: 'verified_from_file_header',
    ),
  );
}
