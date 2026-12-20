import 'dart:developer' as developer;

import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_tts/flutter_tts.dart';

class SpeechService {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();
  bool _isInitialized = false;

  /// Locale pengenalan suara selalu Bahasa Indonesia, apa pun bahasa sistem HP.
  ///
  /// Sengaja tidak memakai `SpeechToText.locales()`: di Android 13+ daftar itu
  /// hanya berisi bahasa sistem + paket bahasa offline yang sudah terunduh,
  /// sehingga di HP berbahasa Inggris tanpa paket offline Indonesia hasilnya
  /// jatuh ke en-US. Pengenal suara Google tetap menerima id-ID (online).
  static const String localeId = 'id-ID';

  /// Callback sesi mendengarkan yang sedang berjalan (dipanggil sekali).
  void Function()? _onDone;

  void _finish() {
    final done = _onDone;
    _onDone = null;
    done?.call();
  }

  SpeechService() {
    _initTts();
  }

  /// Kecepatan bicara efektif relatif terhadap normal (1.0 = normal).
  static const double speechRateFactor = 0.9;

  Future<void> _initTts() async {
    await _tts.setLanguage('id-ID'); // Support Indonesian
    // Skala flutter_tts: 0.5 = kecepatan normal (di Android nilainya dikali 2),
    // sehingga 0.9× normal = 0.45.
    await _tts.setSpeechRate(speechRateFactor * 0.5);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);
    // speak() baru selesai setelah suara selesai/dihentikan → durasi feedback
    // suara dan interupsi dapat diukur untuk penelitian.
    await _tts.awaitSpeakCompletion(true);
  }

  Future<bool> _initSpeech() async {
    if (!_isInitialized) {
      _isInitialized = await _speech.initialize(
        onError: (error) {
          developer.log('Speech error: $error', name: 'SpeechService');
          // Mis. tidak ada ucapan / tidak dikenali → akhiri sesi agar UI tidak macet.
          _finish();
        },
        onStatus: (status) {
          developer.log('Speech status: $status', name: 'SpeechService');
          // 'done' baru dikirim setelah hasil akhir diterima, sehingga
          // pertanyaan tidak terpotong.
          if (status == stt.SpeechToText.doneStatus) _finish();
        },
      );
    }
    return _isInitialized;
  }

  /// Mulai mendengarkan. Mengembalikan `false` bila pengenalan suara tidak
  /// tersedia (izin mikrofon ditolak / layanan tidak ada); [onDone] tetap
  /// dipanggil tepat satu kali di setiap kasus.
  Future<bool> startListening(
    void Function(String text) onResult, {
    required void Function() onDone,
  }) async {
    final available = await _initSpeech();
    if (!available) {
      onDone();
      return false;
    }

    _onDone = onDone;
    await _speech.listen(
      onResult: (result) {
        onResult(result.recognizedWords);
        if (result.finalResult) _finish();
      },
      listenOptions: stt.SpeechListenOptions(
        localeId: localeId,
        partialResults: true,
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 3),
      ),
    );
    return true;
  }

  Future<void> stopListening() async {
    await _speech.stop();
  }

  /// Membacakan seluruh teks (tanpa dipotong, agar isi feedback suara sama
  /// dengan teks). Future selesai saat pembacaan selesai atau dihentikan.
  Future<void> speak(String text) async {
    await _tts.stop();
    await _tts.speak(text);
  }

  Future<void> stopSpeaking() async {
    await _tts.stop();
  }

  void dispose() {
    _tts.stop();
    _speech.cancel();
  }
}
