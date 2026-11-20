// Android/desktop record to an app-private temp file; the web build records
// through the browser microphone into memory. Both produce PCM16 16 kHz WAV.
export 'platform_audio_io.dart'
    if (dart.library.js_interop) 'platform_audio_web.dart';
