import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_1/models/balinese_mask.dart';
import 'package:flutter_application_1/research/block_randomizer.dart';
import 'package:flutter_application_1/services/openai_service.dart';
import 'package:flutter_application_1/research/research_instruments.dart';
import 'package:flutter_application_1/research/research_logger.dart';
import 'package:flutter_application_1/research/research_models.dart';

StudySession _session({StudyCondition condition = StudyCondition.voice}) => StudySession(
      id: 'R01_1',
      participantId: 'R01',
      condition: condition,
      allocation: 'blok',
      age: 21,
      gender: 'Perempuan',
      arExperience: 'Belum',
      chatbotExperience: 'Pernah',
      priorFamiliarity: 2,
      createdAt: DateTime(2026, 11, 16, 10),
    );

void main() {
  const qs = ResearchInstruments.knowledgeTest;

  test('hanya dua kondisi: teks dan suara', () {
    expect(StudyCondition.values, hasLength(2));
    expect(StudyCondition.text.showsText, isTrue);
    expect(StudyCondition.text.usesVoice, isFalse);
    expect(StudyCondition.voice.usesVoice, isTrue);
    expect(StudyCondition.voice.showsText, isFalse);
    expect(StudyCondition.fromCode('suara_teks'), isNull); // data lama
  });

  test('skor pre/post dan gain', () {
    final s = _session();
    // pre: 3 dari 12 benar (25%), post: 9 dari 12 benar (75%)
    s.preTest = {
      for (var i = 0; i < qs.length; i++)
        qs[i].id: i < 3 ? qs[i].correctIndex : (qs[i].correctIndex + 1) % 4,
    };
    s.postTest = {
      for (var i = 0; i < qs.length; i++)
        qs[i].id: i < 9 ? qs[i].correctIndex : (qs[i].correctIndex + 1) % 4,
    };
    final m = SessionMetrics.from(s);
    expect(m.preScore, closeTo(25, 1e-9));
    expect(m.postScore, closeTo(75, 1e-9));
    expect(m.gain, closeTo((75 - 25) / 75, 1e-9));
    expect(SessionMetrics.interpretGain(m.gain), 'Sedang');
  });

  test('Paas disimpan apa adanya; UES membalik item PU', () {
    final s = _session()..paas = 6;
    s.ues = {for (final i in ResearchInstruments.uesSf) i.id: i.reversed ? 1 : 5};
    final m = SessionMetrics.from(s);
    expect(m.paas, 6);
    expect(m.uesSubscales['PU'], 5); // 1 dibalik → 5
    expect(m.uesTotal, 5);
  });

  test('manipulation check: modalitas yang dipersepsikan harus cocok', () {
    final voice = _session()..manipulationCheck = {'MC1': 1, 'MC3': 0};
    expect(SessionMetrics.from(voice).manipulationCheckPassed, isTrue);

    final wrong = _session()..manipulationCheck = {'MC1': 2, 'MC3': 0}; // "teks dan suara"
    expect(SessionMetrics.from(wrong).manipulationCheckPassed, isFalse);

    final leaked = _session(condition: StudyCondition.text)
      ..manipulationCheck = {'MC1': 0, 'MC3': 1}; // modalitas lain muncul
    expect(SessionMetrics.from(leaked).manipulationCheckPassed, isFalse);

    expect(SessionMetrics.from(_session()).manipulationCheckPassed, isNull);
  });

  test('indikator perilaku dari log event (kondisi suara + putar ulang)', () {
    final s = _session()..manipulationCheck = {'MC1': 1, 'MC3': 0};
    final t0 = DateTime(2026, 11, 16, 10);
    DateTime at(int sec) => t0.add(Duration(seconds: sec));
    s.arStartedAt = t0;
    s.arEndedAt = at(300);
    s.events = [
      ResearchEvent(at(3), 'mask_view', {'mask': 'barong'}),
      ResearchEvent(at(5), 'listen_start', {'mask': 'barong'}),
      ResearchEvent(at(9), 'listen_end', {'mask': 'barong', 'empty': false}),
      ResearchEvent(at(9), 'question', {'mask': 'barong', 'source': 'voice', 'text': 'apa makna barong', 'words': 3}),
      ResearchEvent(at(11), 'ai_response', {'mask': 'barong', 'latencyMs': 2000, 'voice': true, 'text': false}),
      ResearchEvent(at(11), 'tts_start', {'mask': 'barong', 'replay': false}),
      ResearchEvent(at(20), 'tts_end', {'mask': 'barong', 'replay': false, 'completed': true}),
      // putar ulang → bukan pemutaran baru, tetapi menggeser akhir umpan balik
      ResearchEvent(at(21), 'tts_replay', {'mask': 'barong'}),
      ResearchEvent(at(21), 'tts_start', {'mask': 'barong', 'replay': true}),
      ResearchEvent(at(30), 'tts_end', {'mask': 'barong', 'replay': true, 'completed': true}),
      // jeda berpikir 6 dtk setelah putar ulang selesai
      ResearchEvent(at(36), 'listen_start', {'mask': 'barong'}),
      ResearchEvent(at(39), 'listen_end', {'mask': 'barong', 'empty': true}),
      ResearchEvent(at(40), 'mask_view', {'mask': 'rangda'}),
      ResearchEvent(at(42), 'question', {'mask': 'rangda', 'source': 'chip', 'text': 'tolong ulangi lagi', 'words': 3}),
      ResearchEvent(at(45), 'ai_response', {'mask': 'rangda', 'latencyMs': 3000, 'voice': true, 'text': false}),
      ResearchEvent(at(50), 'tts_end', {'mask': 'rangda', 'replay': false, 'completed': false}),
      ResearchEvent(at(52), 'question', {'mask': 'rangda', 'source': 'chip', 'text': 'apa fungsinya', 'words': 2}),
      ResearchEvent(at(55), 'ai_response', {'mask': 'rangda', 'latencyMs': 4000, 'error': true, 'voice': false, 'text': false}),
      // jeda 400 dtk → idle, tidak dihitung
      ResearchEvent(at(455), 'listen_start', {'mask': 'rangda'}),
    ];
    final m = SessionMetrics.from(s);
    expect(m.arDurationSec, 300);
    expect(m.totalQuestions, 3);
    expect(m.voiceQuestions, 1);
    expect(m.chipQuestions, 2);
    expect(m.masksViewed, 2);
    expect(m.masksExplored, 2);
    expect(m.failedListens, 1);
    expect(m.clarificationRequests, 1);
    expect(m.avgAiLatencySec, closeTo(3, 1e-9));
    expect(m.audioReplays, 1);
    expect(m.ttsPlayed, 2); // putar ulang tidak dihitung
    expect(m.ttsCompletionRate, 0.5);
    expect(m.deliveryFailures, 1);
    // jeda: 6 dtk (setelah putar ulang) dan 2 dtk (chip setelah tts rangda)
    expect(m.avgThinkTimeSec, closeTo(4, 1e-9));
    expect(m.logConsistent, isTrue);
    expect(m.treatmentValid, isTrue);
  });

  test('log tidak konsisten bila suara terputar pada kondisi teks', () {
    final s = _session(condition: StudyCondition.text);
    final t = DateTime(2026, 11, 16, 10);
    s.events = [
      ResearchEvent(t, 'question', {'mask': 'barong', 'source': 'chip', 'text': 'x', 'words': 1}),
      ResearchEvent(t, 'ai_response', {'mask': 'barong', 'latencyMs': 1000, 'voice': false, 'text': true}),
      ResearchEvent(t, 'tts_end', {'mask': 'barong', 'replay': false, 'completed': true}),
    ];
    expect(SessionMetrics.from(s).logConsistent, isFalse);
  });

  test('block randomization: setiap blok 4 berisi 2 teks + 2 suara', () {
    final seq = BlockRandomizer.makeSequence(50, Random(7));
    expect(seq, hasLength(200));
    for (var b = 0; b < seq.length; b += BlockRandomizer.blockSize) {
      final block = seq.sublist(b, b + BlockRandomizer.blockSize);
      expect(block.where((c) => c == StudyCondition.text), hasLength(2));
    }
    // urutan memang diacak (tidak selalu sama di setiap blok)
    final firsts = {for (var b = 0; b < seq.length; b += 4) seq[b]};
    expect(firsts, hasLength(2));
  });

  test('block randomization: alokasi tersimpan dan berurutan', () async {
    SharedPreferences.setMockInitialValues({});
    final r = BlockRandomizer.instance;
    final first = [for (var i = 0; i < 8; i++) await r.next()];
    expect(await r.used(), 8);
    expect(first.where((c) => c == StudyCondition.voice), hasLength(4));
    expect((await r.sequence()).sublist(0, 8), first);
  });

  test('CSV ringkasan memiliki jumlah kolom header = baris data', () {
    final s = _session()..comment = 'ada koma, dan "kutip"';
    final unassigned = StudySession(
      id: 'R02_1',
      participantId: 'R02',
      age: 20,
      gender: 'Laki-laki',
      arExperience: 'Pernah',
      chatbotExperience: 'Pernah',
      priorFamiliarity: 1,
      createdAt: DateTime(2026, 11, 16, 11),
    );
    final csv = ResearchLogger.instance.exportSummaryCsv([s, unassigned]);
    final lines = csv.split('\n');
    expect(lines, hasLength(3));
    final headerCols = lines[0].split(',').length;
    for (final line in lines.skip(1)) {
      // hapus sel berkutip sebelum menghitung koma
      final dataCols = line.replaceAll(RegExp(r'"(?:[^"]|"")*"'), 'X').split(',').length;
      expect(dataCols, headerCols);
    }
  });

  test('sesi tersimpan ulang tanpa kehilangan data baru', () {
    final s = _session()
      ..paas = 4
      ..manipulationCheck = {'MC1': 1, 'MC3': 0, 'MC5': 0};
    final back = StudySession.fromJson(s.toJson());
    expect(back.condition, StudyCondition.voice);
    expect(back.allocation, 'blok');
    expect(back.paas, 4);
    expect(back.arExperience, 'Belum');
    expect(back.manipulationCheck['MC5'], 0);
  });

  test('prompt AI memuat seluruh basis pengetahuan topeng aktif dan batas domain', () {
    final mask = BalineseMask.sampleMasks.firstWhere((m) => m.id == 'sidhakarya');
    final p = OpenAIService.buildSystemPrompt(mask);
    for (final part in [mask.name, mask.category, mask.ritualType, mask.material,
        mask.description, mask.philosophy, mask.historicalOrigin]) {
      expect(p, contains(part));
    }
    expect(p, contains('hanya dapat membahas Topeng Bali'));
    expect(p, contains('2–3 kalimat'));
  });
}
