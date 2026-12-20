import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'research_instruments.dart';
import 'research_models.dart';

/// Menyimpan sesi penelitian dan mencatat event interaksi selama sesi AR.
///
/// Event hanya dicatat saat [isRecording] = true (di antara [startAr] dan
/// [endAr]), sehingga penggunaan aplikasi biasa tidak ikut terekam.
class ResearchLogger {
  ResearchLogger._();
  static final ResearchLogger instance = ResearchLogger._();

  static const String _prefsKey = 'research_sessions_v1';

  StudySession? _active;
  StudySession? get active => _active;

  bool get isRecording =>
      _active != null && _active!.arStartedAt != null && _active!.arEndedAt == null;

  /// Kondisi yang berlaku di layar AR; `null` di luar sesi penelitian.
  StudyCondition? get condition => isRecording ? _active!.condition : null;

  /// Di luar sesi penelitian aplikasi memakai mode bebas: suara + teks.
  bool get usesVoice => condition?.usesVoice ?? true;
  bool get showsText => condition?.showsText ?? true;

  void begin(StudySession session) => _active = session;

  void log(String type, [Map<String, dynamic>? data]) {
    if (!isRecording) return;
    _active!.events.add(ResearchEvent(DateTime.now(), type, data));
  }

  void startAr() {
    final s = _active;
    if (s == null) return;
    s.arStartedAt = DateTime.now();
    s.arEndedAt = null;
    log('ar_start');
  }

  Future<void> endAr() async {
    final s = _active;
    if (s == null || !isRecording) return;
    log('ar_end');
    s.arEndedAt = DateTime.now();
    await saveActive();
  }

  Future<void> complete() async {
    final s = _active;
    if (s == null) return;
    s.completedAt = DateTime.now();
    await saveActive();
    _active = null;
  }

  void abandon() => _active = null;

  // ───────────────────────── Persistensi ─────────────────────────

  Future<List<StudySession>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null) return [];
    final list = jsonDecode(raw) as List;
    return list
        .map((e) => StudySession.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  Future<void> _writeAll(List<StudySession> sessions) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      jsonEncode(sessions.map((s) => s.toJson()).toList()),
    );
  }

  Future<void> saveActive() async {
    final s = _active;
    if (s == null) return;
    final all = await loadAll();
    all.removeWhere((e) => e.id == s.id);
    all.add(s);
    await _writeAll(all);
  }

  Future<void> delete(String id) async {
    final all = await loadAll();
    all.removeWhere((e) => e.id == id);
    await _writeAll(all);
  }

  Future<bool> participantExists(String participantId) async {
    final all = await loadAll();
    return all.any((s) => s.participantId == participantId);
  }

  // ───────────────────────── Ekspor CSV ─────────────────────────

  static String _cell(Object? v) {
    if (v == null) return '';
    if (v is double) return v.toStringAsFixed(3);
    final s = v.toString();
    if (s.contains(',') || s.contains('"') || s.contains('\n')) {
      return '"${s.replaceAll('"', '""')}"';
    }
    return s;
  }

  static String _row(List<Object?> cells) => cells.map(_cell).join(',');

  /// Satu baris per partisipan: data demografi, jawaban mentah setiap item,
  /// dan seluruh skor/indikator yang sudah dihitung. Siap diolah di SPSS/Excel.
  String exportSummaryCsv(List<StudySession> sessions) {
    final k = ResearchInstruments.knowledgeTest;
    final ues = ResearchInstruments.uesSf;
    final mc = ResearchInstruments.manipulationCheck;

    final header = <String>[
      'session_id', 'participant_id', 'condition', 'allocation', 'age',
      'gender', 'ar_experience', 'chatbot_experience', 'prior_familiarity',
      'created_at', 'completed', 'treatment_valid',
      // Cultural understanding
      'pre_score', 'post_score', 'gain', 'gain_category',
      // Cognitive load
      'paas', 'avg_think_time_sec', 'clarification_requests',
      'failed_listens', 'avg_ai_latency_sec',
      // Engagement
      'ues_total', 'ues_fa', 'ues_pu', 'ues_ae', 'ues_rw',
      'ar_duration_sec', 'total_questions', 'voice_questions',
      'chip_questions', 'masks_viewed', 'masks_explored',
      'avg_question_words', 'history_opens', 'tts_played',
      'tts_completed', 'tts_interrupted', 'tts_completion_rate',
      'audio_replays',
      // Kelayakan perlakuan
      'delivery_failures', 'manipulation_check_passed', 'log_consistent',
      // Item mentah (tes: 1 = benar, 0 = salah; UES: skor mentah sebelum dibalik)
      for (final q in k) 'pre_${q.id}',
      for (final q in k) 'post_${q.id}',
      for (final i in ues) 'ues_${i.id}',
      for (final q in mc) 'mc_${q.id}',
      'comment',
    ];

    int? flag(bool? b) => b == null ? null : (b ? 1 : 0);

    final rows = <String>[_row(header)];
    for (final s in sessions) {
      final m = SessionMetrics.from(s);
      int? correct(Map<String, int> ans, KnowledgeQuestion q) =>
          ans.containsKey(q.id) ? (ans[q.id] == q.correctIndex ? 1 : 0) : null;

      rows.add(_row([
        s.id, s.participantId, s.condition?.code, s.allocation, s.age,
        s.gender, s.arExperience, s.chatbotExperience, s.priorFamiliarity,
        s.createdAt.toIso8601String(), s.isComplete ? 1 : 0,
        flag(m.manipulationCheckPassed == null ? null : m.treatmentValid),
        m.preScore, m.postScore, m.gain, SessionMetrics.interpretGain(m.gain),
        m.paas, m.avgThinkTimeSec, m.clarificationRequests,
        m.failedListens, m.avgAiLatencySec,
        m.uesTotal, m.uesSubscales['FA'], m.uesSubscales['PU'],
        m.uesSubscales['AE'], m.uesSubscales['RW'],
        m.arDurationSec, m.totalQuestions, m.voiceQuestions,
        m.chipQuestions, m.masksViewed, m.masksExplored,
        m.avgQuestionWords, m.historyOpens, m.ttsPlayed,
        m.ttsCompleted, m.ttsInterrupted, m.ttsCompletionRate,
        m.audioReplays,
        m.deliveryFailures, flag(m.manipulationCheckPassed), flag(m.logConsistent),
        for (final q in k) correct(s.preTest, q),
        for (final q in k) correct(s.postTest, q),
        for (final i in ues) s.ues[i.id],
        for (final q in mc) s.manipulationCheck[q.id],
        s.comment,
      ]));
    }
    return rows.join('\n');
  }

  /// Log event mentah (format panjang) untuk analisis detail per interaksi.
  String exportEventsCsv(List<StudySession> sessions) {
    final rows = <String>[
      _row(['session_id', 'participant_id', 'condition', 'timestamp',
        'elapsed_sec', 'event', 'data_json']),
    ];
    for (final s in sessions) {
      final start = s.arStartedAt;
      for (final e in s.events) {
        rows.add(_row([
          s.id,
          s.participantId,
          s.condition?.code,
          e.time.toIso8601String(),
          start == null ? null : e.time.difference(start).inMilliseconds / 1000,
          e.type,
          jsonEncode(e.data),
        ]));
      }
    }
    return rows.join('\n');
  }
}
