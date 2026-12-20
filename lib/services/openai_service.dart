import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/balinese_mask.dart';

/// Agen percakapan "Taksu AR" melalui OpenAI Chat Completions API.
class OpenAIService {
  static const String _apiKeyPrefKey = 'openai_api_key';
  static const String _baseUrl = 'https://api.openai.com/v1/chat/completions';

  /// Model dan parameter generasi; sama untuk kondisi teks maupun suara.
  static const String model = 'gpt-4o-mini';
  static const double temperature = 0.7;
  static const int maxTokens = 256;

  /// Batas tunggu jawaban; lewat dari ini dianggap gagal (dicatat di log).
  static const Duration timeout = Duration(seconds: 25);

  /// Key bawaan build, disuntikkan dengan
  /// `flutter build apk --dart-define-from-file=openai_key.json`.
  static const String _buildApiKey = String.fromEnvironment('OPENAI_API_KEY');

  /// Key yang disimpan di Pengaturan diutamakan; bila kosong, pakai key bawaan build.
  Future<String> getApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_apiKeyPrefKey) ?? '';
    return saved.isNotEmpty ? saved : _buildApiKey;
  }

  Future<void> saveApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_apiKeyPrefKey, key);
  }

  Future<String> askQuestion(
    String question,
    List<Map<String, String>> history, {
    BalineseMask? activeMask,
  }) async {
    final apiKey = await getApiKey();

    // Mode demo cerdas khusus Budaya Topeng Bali jika API Key belum diisi
    if (apiKey.isEmpty) {
      return _generateBalineseDemoResponse(question, activeMask);
    }

    final messages = <Map<String, String>>[
      {'role': 'system', 'content': buildSystemPrompt(activeMask)},
      // Riwayat percakapan (item terakhir = pertanyaan saat ini, ditambahkan di bawah)
      for (int i = 0; i < history.length - 1; i++)
        {
          'role': history[i]['role'] == 'user' ? 'user' : 'assistant',
          'content': history[i]['text'] ?? '',
        },
      {'role': 'user', 'content': question},
    ];

    final response = await http
        .post(
          Uri.parse(_baseUrl),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $apiKey',
          },
          body: jsonEncode({
            'model': model,
            'messages': messages,
            'temperature': temperature,
            'max_tokens': maxTokens,
          }),
        )
        .timeout(timeout);

    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode == 200) {
      final text = data['choices']?[0]?['message']?['content'] as String?;
      return (text == null || text.trim().isEmpty)
          ? 'Om Swastyastu, tidak ada respon yang diterima.'
          : text.trim();
    }
    final error = data is Map ? data['error'] : null;
    final message = error is Map ? error['message'] : null;
    throw Exception('OpenAI API: ${message ?? 'HTTP ${response.statusCode}'}');
  }

  /// Instruksi sistem "Taksu AR". Seluruh atribut basis pengetahuan topeng
  /// aktif disertakan sebagai konteks (context injection) agar jawaban
  /// bersandar pada materi yang telah divalidasi, dan sama untuk kondisi
  /// teks maupun suara (Subbab 3.3.3).
  static String buildSystemPrompt(BalineseMask? mask) {
    final knowledge = mask == null
        ? 'Belum ada topeng yang dipilih.'
        : [
            'Nama: ${mask.name} (${mask.subtitle})',
            'Kategori: ${mask.category}',
            'Tipe karakter: ${mask.characterType}',
            'Jenis tari/ritual: ${mask.ritualType}',
            'Bahan: ${mask.material}',
            'Ciri dan deskripsi: ${mask.description}',
            'Filosofi dan makna: ${mask.philosophy}',
            'Asal-usul dan konteks: ${mask.historicalOrigin}',
          ].join('\n');

    return 'Anda adalah "Taksu AR", kurator dan budayawan ahli Topeng Tradisional Bali. '
        'Pengguna sedang mengamati objek 3D topeng berikut.\n\n'
        'BASIS PENGETAHUAN TOPENG AKTIF:\n$knowledge\n\n'
        'ATURAN:\n'
        '1. Utamakan informasi dari basis pengetahuan di atas. Jika informasi yang ditanyakan '
        'tidak tersedia, katakan dengan jujur bahwa informasi tersebut belum tersedia.\n'
        '2. Hanya bahas Topeng Bali dan budaya yang berkaitan. Jika pertanyaan di luar topik, '
        'jawab dengan sopan bahwa Anda hanya dapat membahas Topeng Bali.\n'
        '3. Jangan menguraikan mantra atau pengetahuan sakral yang bersifat terbatas.\n'
        '4. Jawab secara santun dan ringkas, maksimal 2–3 kalimat, dalam Bahasa Indonesia yang '
        'alami, tanpa format markdown, agar nyaman dibaca maupun didengar melalui suara (TTS).';
  }

  String _generateBalineseDemoResponse(String question, BalineseMask? mask) {
    final q = question.toLowerCase();
    final name = mask?.name ?? 'Topeng Bali';

    if (q.contains('filosofi') || q.contains('makna')) {
      if (mask != null) {
        return 'Filosofi ${mask.name}: ${mask.philosophy} Ini mencerminkan kearifan lokal Bali yang sangat luhur.';
      }
      return 'Topeng Bali mengandung taksu sakral dan konsep Rwa Bhineda, yaitu keseimbangan abadi antara kebaikan dan kejahatan di alam semesta.';
    } else if (q.contains('kayu') ||
        q.contains('pule') ||
        q.contains('bahan')) {
      return 'Topeng Bali umumnya dipahat dari Kayu Pule keramat karena seratnya halus, tahan lama, dan dipercaya memiliki getaran spiritual magis.';
    } else if (q.contains('barong') || q.contains('rangda')) {
      return 'Pertarungan Barong dan Rangda adalah pertarungan tanpa akhir antara Dharma dan Adharma. Keduanya saling melengkapi demi keharmonisan kosmos.';
    } else if (q.contains('upacara') ||
        q.contains('tari') ||
        q.contains('kapan')) {
      return '$name biasa ditarikan pada upacara Piodalan di Pura sebagai sarana persembahan suci dan pembersihan spiritual desa (Panglukatan).';
    } else if (q.contains('halo') || q.contains('siapa')) {
      return 'Om Swastyastu! Saya Taksu AR, pemandu budaya Topeng Bali Anda. Anda sedang mengamati $name. Silakan tanyakan sejarah atau filosofinya!';
    } else {
      return 'Pertanyaan tentang $name: "$question" telah dicatat. Masukkan OpenAI API Key Anda di Pengaturan untuk eksplorasi AI tanpa batas!';
    }
  }
}
