import 'research_instruments.dart';

/// Kondisi eksperimen (variabel independen: modalitas umpan balik).
///
/// Sesuai desain penelitian (Subbab 3.3.7 & 3.5.2.1) hanya ada dua kondisi
/// between-subjects. Modalitas gabungan teks + suara tidak menjadi kondisi
/// eksperimen; mode tersebut hanya dipakai di luar sesi penelitian.
enum StudyCondition {
  text('teks', 'Teks', 'Jawaban sistem hanya ditampilkan sebagai teks di layar'),
  voice('suara', 'Suara', 'Jawaban sistem hanya disampaikan melalui suara (text-to-speech)');

  final String code;
  final String label;
  final String description;

  const StudyCondition(this.code, this.label, this.description);

  bool get usesVoice => this == StudyCondition.voice;
  bool get showsText => this == StudyCondition.text;

  /// `null` untuk kode yang tidak dikenal (mis. data lama tiga kondisi).
  static StudyCondition? fromCode(String? code) {
    for (final c in values) {
      if (c.code == code) return c;
    }
    return null;
  }
}

class ResearchEvent {
  final DateTime time;
  final String type;
  final Map<String, dynamic> data;

  ResearchEvent(this.time, this.type, [Map<String, dynamic>? data])
      : data = data ?? {};

  Map<String, dynamic> toJson() => {
        't': time.toIso8601String(),
        'type': type,
        'data': data,
      };

  factory ResearchEvent.fromJson(Map<String, dynamic> j) => ResearchEvent(
        DateTime.parse(j['t'] as String),
        j['type'] as String,
        Map<String, dynamic>.from(j['data'] as Map? ?? {}),
      );
}

class StudySession {
  final String id;
  final String participantId;
  final int? age;
  final String gender;
  final String arExperience; // 'Pernah' / 'Belum'
  final String chatbotExperience; // 'Pernah' / 'Belum'
  final int priorFamiliarity; // 1–5: pengetahuan awal tentang Topeng Bali (penyaringan)
  final DateTime createdAt;

  /// Ditetapkan SETELAH pre-test (Tabel 3.18 tahap 4). `null` = belum ditetapkan.
  StudyCondition? condition;

  /// Cara penempatan kelompok: 'blok' (block randomization) atau 'manual'.
  String allocation;

  DateTime? arStartedAt;
  DateTime? arEndedAt;
  DateTime? completedAt;

  /// questionId → indeks opsi ASLI yang dipilih (lihat KnowledgeQuestion.options)
  Map<String, int> preTest = {};
  Map<String, int> postTest = {};

  /// Skala usaha mental Paas, 1–9.
  int? paas;
  Map<String, int> ues = {};

  /// questionId → indeks opsi (lihat ResearchInstruments.manipulationCheck)
  Map<String, int> manipulationCheck = {};
  String comment = '';
  List<ResearchEvent> events = [];

  StudySession({
    required this.id,
    required this.participantId,
    required this.age,
    required this.gender,
    required this.arExperience,
    required this.chatbotExperience,
    required this.priorFamiliarity,
    required this.createdAt,
    this.condition,
    this.allocation = '',
  });

  bool get isComplete => completedAt != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'participantId': participantId,
        'condition': condition?.code,
        'allocation': allocation,
        'age': age,
        'gender': gender,
        'arExperience': arExperience,
        'chatbotExperience': chatbotExperience,
        'priorFamiliarity': priorFamiliarity,
        'createdAt': createdAt.toIso8601String(),
        'arStartedAt': arStartedAt?.toIso8601String(),
        'arEndedAt': arEndedAt?.toIso8601String(),
        'completedAt': completedAt?.toIso8601String(),
        'preTest': preTest,
        'postTest': postTest,
        'paas': paas,
        'ues': ues,
        'manipulationCheck': manipulationCheck,
        'comment': comment,
        'events': events.map((e) => e.toJson()).toList(),
      };

  factory StudySession.fromJson(Map<String, dynamic> j) {
    Map<String, int> m(String k) =>
        Map<String, int>.from((j[k] as Map?)?.map((key, v) => MapEntry(key as String, (v as num).toInt())) ?? {});
    DateTime? d(String k) => j[k] == null ? null : DateTime.parse(j[k] as String);

    return StudySession(
      id: j['id'] as String,
      participantId: j['participantId'] as String,
      condition: StudyCondition.fromCode(j['condition'] as String?),
      allocation: j['allocation'] as String? ?? '',
      age: (j['age'] as num?)?.toInt(),
      gender: j['gender'] as String? ?? '',
      arExperience: j['arExperience'] as String? ?? '',
      chatbotExperience: j['chatbotExperience'] as String? ?? '',
      priorFamiliarity: (j['priorFamiliarity'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.parse(j['createdAt'] as String),
    )
      ..arStartedAt = d('arStartedAt')
      ..arEndedAt = d('arEndedAt')
      ..completedAt = d('completedAt')
      ..preTest = m('preTest')
      ..postTest = m('postTest')
      ..paas = (j['paas'] as num?)?.toInt()
      ..ues = m('ues')
      ..manipulationCheck = m('manipulationCheck')
      ..comment = j['comment'] as String? ?? ''
      ..events = ((j['events'] as List?) ?? [])
          .map((e) => ResearchEvent.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
  }
}

/// Skor dan indikator yang dihitung dari satu sesi.
class SessionMetrics {
  // ── Cultural Understanding ──
  final double? preScore; // 0–100
  final double? postScore; // 0–100
  final double? gain; // (post − pre) / (100 − pre)

  // ── Cognitive Load ──
  final int? paas; // 1–9
  final double? avgThinkTimeSec; // jeda dari akhir umpan balik → pertanyaan berikutnya
  final int clarificationRequests; // "ulangi", "maksudnya", "tidak paham", ...
  final int failedListens; // rekaman suara kosong / tidak terdeteksi
  final double? avgAiLatencySec;

  // ── User Engagement ──
  final Map<String, double?> uesSubscales; // FA, PU, AE, RW
  final double? uesTotal;
  final double? arDurationSec;
  final int totalQuestions;
  final int voiceQuestions;
  final int chipQuestions;
  final int masksViewed;
  final int masksExplored; // topeng yang ditanyai ≥ 1 kali
  final double? avgQuestionWords;
  final int historyOpens;
  final int ttsPlayed; // pemutaran pertama setiap jawaban (tanpa putar ulang)
  final int ttsCompleted;
  final int ttsInterrupted;
  final int audioReplays; // jumlah putar ulang audio

  // ── Kelayakan perlakuan ──
  final int deliveryFailures; // jawaban gagal disampaikan (galat AI/jaringan)
  final bool? manipulationCheckPassed;
  final bool? logConsistent;

  SessionMetrics._({
    required this.preScore,
    required this.postScore,
    required this.gain,
    required this.paas,
    required this.avgThinkTimeSec,
    required this.clarificationRequests,
    required this.failedListens,
    required this.avgAiLatencySec,
    required this.uesSubscales,
    required this.uesTotal,
    required this.arDurationSec,
    required this.totalQuestions,
    required this.voiceQuestions,
    required this.chipQuestions,
    required this.masksViewed,
    required this.masksExplored,
    required this.avgQuestionWords,
    required this.historyOpens,
    required this.ttsPlayed,
    required this.ttsCompleted,
    required this.ttsInterrupted,
    required this.audioReplays,
    required this.deliveryFailures,
    required this.manipulationCheckPassed,
    required this.logConsistent,
  });

  double? get ttsCompletionRate =>
      ttsPlayed == 0 ? null : ttsCompleted / ttsPlayed;

  /// Sesi layak dianalisis bila manipulation check dan log sama-sama sesuai.
  bool get treatmentValid =>
      manipulationCheckPassed == true && logConsistent == true;

  /// Jeda > batas ini dianggap pengguna sedang tidak berinteraksi (idle)
  /// dan tidak dihitung dalam rata-rata think time.
  static const double maxThinkGapSec = 120;

  static const List<String> clarificationKeywords = [
    'ulang',
    'maksud',
    'tidak paham',
    'tidak mengerti',
    'gak paham',
    'nggak paham',
    'kurang jelas',
    'tidak jelas',
    'apa artinya',
    'jelaskan lagi',
    'sekali lagi',
  ];

  static bool isClarification(String text) {
    final t = text.toLowerCase();
    return clarificationKeywords.any(t.contains);
  }

  /// Bandingkan jawaban manipulation check dengan kondisi sesi.
  static bool? evaluateManipulationCheck(
    StudyCondition? condition,
    Map<String, int> answers,
  ) {
    final perceived = answers['MC1'];
    final otherModality = answers['MC3'];
    if (condition == null || perceived == null || otherModality == null) {
      return null;
    }
    final expected = condition == StudyCondition.text
        ? ResearchInstruments.mcModalityText
        : ResearchInstruments.mcModalityVoice;
    return perceived == expected && otherModality == ResearchInstruments.mcNo;
  }

  factory SessionMetrics.from(StudySession s) {
    double? score(Map<String, int> answers) {
      if (answers.isEmpty) return null;
      final qs = ResearchInstruments.knowledgeTest;
      final correct = qs.where((q) => answers[q.id] == q.correctIndex).length;
      return correct / qs.length * 100;
    }

    double? mean(Iterable<num> xs) =>
        xs.isEmpty ? null : xs.fold<num>(0, (a, b) => a + b) / xs.length;

    final pre = score(s.preTest);
    final post = score(s.postTest);
    final gain = (pre != null && post != null && pre < 100)
        ? (post - pre) / (100 - pre)
        : null;

    // UES: item PU dibalik (6 − x)
    int uesValue(LikertItem item) {
      final v = s.ues[item.id]!;
      return item.reversed ? 6 - v : v;
    }

    final answeredUes =
        ResearchInstruments.uesSf.where((i) => s.ues.containsKey(i.id));
    final subscales = <String, double?>{
      for (final sub in ['FA', 'PU', 'AE', 'RW'])
        sub: mean(answeredUes.where((i) => i.subscale == sub).map(uesValue)),
    };

    // ── Indikator perilaku dari log ──
    int total = 0, voiceQ = 0, chipQ = 0, history = 0, replays = 0;
    int ttsPlayed = 0, ttsDone = 0, ttsInt = 0, failed = 0, clar = 0;
    int deliveryFailures = 0, ttsAny = 0, textShown = 0;
    final viewed = <String>{};
    final asked = <String>{};
    final words = <int>[];
    final latencies = <double>[];
    final thinkGaps = <double>[];
    DateTime? feedbackEnd;

    for (final e in s.events) {
      switch (e.type) {
        case 'mask_view':
          viewed.add(e.data['mask'] as String);
        case 'listen_start':
          if (feedbackEnd != null) {
            final gap = e.time.difference(feedbackEnd).inMilliseconds / 1000;
            if (gap <= maxThinkGapSec) thinkGaps.add(gap);
            feedbackEnd = null;
          }
        case 'listen_end':
          if (e.data['empty'] == true) failed++;
        case 'question':
          total++;
          if (e.data['source'] == 'voice') {
            voiceQ++;
          } else {
            chipQ++;
            // Pertanyaan chip tidak melewati listen_start → hitung jeda di sini.
            if (feedbackEnd != null) {
              final gap = e.time.difference(feedbackEnd).inMilliseconds / 1000;
              if (gap <= maxThinkGapSec) thinkGaps.add(gap);
            }
          }
          feedbackEnd = null;
          asked.add(e.data['mask'] as String);
          words.add((e.data['words'] as num).toInt());
          if (isClarification(e.data['text'] as String? ?? '')) clar++;
        case 'ai_response':
          latencies.add((e.data['latencyMs'] as num) / 1000);
          if (e.data['error'] == true) deliveryFailures++;
          if (e.data['text'] == true) textShown++;
          // Kondisi teks: umpan balik selesai saat teks muncul.
          if (e.data['voice'] != true) feedbackEnd = e.time;
        case 'tts_replay':
          replays++;
        case 'tts_end':
          ttsAny++;
          if (e.data['replay'] != true) {
            ttsPlayed++;
            if (e.data['completed'] == true) {
              ttsDone++;
            } else {
              ttsInt++;
            }
          }
          feedbackEnd = e.time;
        case 'history_open':
          history++;
      }
    }

    final arDur = (s.arStartedAt != null && s.arEndedAt != null)
        ? s.arEndedAt!.difference(s.arStartedAt!).inMilliseconds / 1000
        : null;

    // Log harus menunjukkan perlakuan berjalan sesuai kondisi:
    // kondisi teks → tidak ada suara & teks tampil; kondisi suara → ada suara
    // & teks jawaban tidak pernah ditampilkan.
    bool? logConsistent;
    if (s.condition != null && total > 0) {
      logConsistent = s.condition == StudyCondition.text
          ? ttsAny == 0 && textShown > 0
          : ttsAny > 0 && textShown == 0;
    }

    return SessionMetrics._(
      preScore: pre,
      postScore: post,
      gain: gain,
      paas: s.paas,
      avgThinkTimeSec: mean(thinkGaps),
      clarificationRequests: clar,
      failedListens: failed,
      avgAiLatencySec: mean(latencies),
      uesSubscales: subscales,
      uesTotal: answeredUes.length == ResearchInstruments.uesSf.length
          ? mean(answeredUes.map(uesValue))
          : null,
      arDurationSec: arDur,
      totalQuestions: total,
      voiceQuestions: voiceQ,
      chipQuestions: chipQ,
      masksViewed: viewed.length,
      masksExplored: asked.length,
      avgQuestionWords: mean(words),
      historyOpens: history,
      ttsPlayed: ttsPlayed,
      ttsCompleted: ttsDone,
      ttsInterrupted: ttsInt,
      audioReplays: replays,
      deliveryFailures: deliveryFailures,
      manipulationCheckPassed:
          evaluateManipulationCheck(s.condition, s.manipulationCheck),
      logConsistent: logConsistent,
    );
  }

  /// Kategori gain menurut Hake (1999).
  static String interpretGain(double? g) {
    if (g == null) return '-';
    if (g >= 0.7) return 'Tinggi';
    if (g >= 0.3) return 'Sedang';
    return 'Rendah';
  }
}
