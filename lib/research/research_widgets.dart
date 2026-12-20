import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'research_instruments.dart';
import 'research_models.dart';

// ───────────────────────── Kerangka langkah ─────────────────────────

class StepScaffold extends StatelessWidget {
  final String stepLabel;
  final String title;
  final String? instruction;
  final List<Widget> children;
  final String buttonLabel;
  final VoidCallback? onNext;
  final String? pendingHint;

  const StepScaffold({
    super.key,
    required this.stepLabel,
    required this.title,
    this.instruction,
    required this.children,
    this.buttonLabel = 'LANJUT',
    required this.onNext,
    this.pendingHint,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            children: [
              Text(
                stepLabel.toUpperCase(),
                style: const TextStyle(
                  color: AppTheme.primaryColor,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (instruction != null) ...[
                const SizedBox(height: 10),
                Text(
                  instruction!,
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              ...children,
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (onNext == null && pendingHint != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      pendingHint!,
                      style: const TextStyle(color: Colors.white38, fontSize: 11),
                    ),
                  ),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: onNext,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.black,
                      disabledBackgroundColor: AppTheme.surfaceElevated,
                      disabledForegroundColor: Colors.white30,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      buttonLabel,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  final bool highlighted;

  const _Card({required this.child, this.highlighted = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: highlighted
              ? AppTheme.primaryColor.withValues(alpha: 0.45)
              : Colors.white10,
        ),
      ),
      child: child,
    );
  }
}

// ───────────────────────── Likert 1–5 ─────────────────────────

class LikertStep extends StatefulWidget {
  final String stepLabel;
  final String title;
  final String instruction;
  final List<LikertItem> items;
  final ValueChanged<Map<String, int>> onSubmit;

  const LikertStep({
    super.key,
    required this.stepLabel,
    required this.title,
    required this.instruction,
    required this.items,
    required this.onSubmit,
  });

  @override
  State<LikertStep> createState() => _LikertStepState();
}

class _LikertStepState extends State<LikertStep> {
  final Map<String, int> _answers = {};

  @override
  Widget build(BuildContext context) {
    final done = _answers.length == widget.items.length;
    return StepScaffold(
      stepLabel: widget.stepLabel,
      title: widget.title,
      instruction: widget.instruction,
      onNext: done ? () => widget.onSubmit(Map.of(_answers)) : null,
      pendingHint: '${_answers.length} dari ${widget.items.length} pernyataan terjawab',
      children: [
        for (var i = 0; i < widget.items.length; i++)
          _Card(
            highlighted: _answers.containsKey(widget.items[i].id),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${i + 1}. ${widget.items[i].text}',
                  style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.4),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (var v = 1; v <= 5; v++)
                      Expanded(
                        child: _ScalePoint(
                          value: v,
                          selected: _answers[widget.items[i].id] == v,
                          onTap: () => setState(() => _answers[widget.items[i].id] = v),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Sangat tidak setuju', style: TextStyle(color: Colors.white38, fontSize: 10)),
                    Text('Sangat setuju', style: TextStyle(color: Colors.white38, fontSize: 10)),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ScalePoint extends StatelessWidget {
  final int value;
  final bool selected;
  final VoidCallback onTap;

  const _ScalePoint({required this.value, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$value, ${ResearchInstruments.likertLabels[value - 1]}',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 40,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppTheme.primaryColor : AppTheme.surfaceElevated,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '$value',
            style: TextStyle(
              color: selected ? Colors.black : Colors.white70,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Skala Usaha Mental Paas ─────────────────────────

class PaasStep extends StatefulWidget {
  final String stepLabel;
  final ValueChanged<int> onSubmit;

  const PaasStep({super.key, required this.stepLabel, required this.onSubmit});

  @override
  State<PaasStep> createState() => _PaasStepState();
}

class _PaasStepState extends State<PaasStep> {
  int? _value;

  @override
  Widget build(BuildContext context) {
    const labels = ResearchInstruments.paasLabels;
    return StepScaffold(
      stepLabel: widget.stepLabel,
      title: 'Usaha Mental',
      instruction:
          '${ResearchInstruments.paasQuestion} Pilih satu angka. Tidak ada jawaban benar atau salah.',
      onNext: _value == null ? null : () => widget.onSubmit(_value!),
      pendingHint: 'Pilih salah satu tingkat usaha mental',
      children: [
        for (var v = 1; v <= labels.length; v++)
          Semantics(
            button: true,
            selected: _value == v,
            label: '$v, ${labels[v - 1]}',
            child: GestureDetector(
              onTap: () => setState(() => _value = v),
              child: Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                decoration: BoxDecoration(
                  color: _value == v
                      ? AppTheme.primaryColor.withValues(alpha: 0.15)
                      : AppTheme.surfaceColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _value == v ? AppTheme.primaryColor : Colors.white10,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _value == v ? AppTheme.primaryColor : AppTheme.surfaceElevated,
                      ),
                      child: Text(
                        '$v',
                        style: TextStyle(
                          color: _value == v ? Colors.black : Colors.white70,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        labels[v - 1],
                        style: TextStyle(
                          color: _value == v ? Colors.white : Colors.white70,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ───────────────────────── Pilihan tunggal (manipulation check) ─────────────────────────

class ChoiceStep extends StatefulWidget {
  final String stepLabel;
  final String title;
  final String instruction;
  final List<ChoiceQuestion> questions;
  final ValueChanged<Map<String, int>> onSubmit;

  const ChoiceStep({
    super.key,
    required this.stepLabel,
    required this.title,
    required this.instruction,
    required this.questions,
    required this.onSubmit,
  });

  @override
  State<ChoiceStep> createState() => _ChoiceStepState();
}

class _ChoiceStepState extends State<ChoiceStep> {
  final Map<String, int> _answers = {};

  @override
  Widget build(BuildContext context) {
    final qs = widget.questions;
    final done = _answers.length == qs.length;
    return StepScaffold(
      stepLabel: widget.stepLabel,
      title: widget.title,
      instruction: widget.instruction,
      onNext: done ? () => widget.onSubmit(Map.of(_answers)) : null,
      pendingHint: '${_answers.length} dari ${qs.length} pertanyaan terjawab',
      children: [
        for (var i = 0; i < qs.length; i++)
          _Card(
            highlighted: _answers.containsKey(qs[i].id),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${i + 1}. ${qs[i].question}',
                  style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.4),
                ),
                const SizedBox(height: 10),
                for (var o = 0; o < qs[i].options.length; o++)
                  _OptionTile(
                    text: qs[i].options[o],
                    selected: _answers[qs[i].id] == o,
                    onTap: () => setState(() => _answers[qs[i].id] = o),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

// ───────────────────────── Tes Pengetahuan ─────────────────────────

class KnowledgeTestStep extends StatefulWidget {
  final String stepLabel;
  final String title;
  final int seed;
  final ValueChanged<Map<String, int>> onSubmit;

  const KnowledgeTestStep({
    super.key,
    required this.stepLabel,
    required this.title,
    required this.seed,
    required this.onSubmit,
  });

  @override
  State<KnowledgeTestStep> createState() => _KnowledgeTestStepState();
}

class _KnowledgeTestStepState extends State<KnowledgeTestStep> {
  /// questionId → indeks opsi asli
  final Map<String, int> _answers = {};
  late final List<KnowledgeQuestion> _questions;
  late final Map<String, List<int>> _optionOrder;

  @override
  void initState() {
    super.initState();
    // Urutan soal & opsi diacak (seed per partisipan per fase) untuk
    // mengurangi efek hafalan posisi jawaban antara pre-test dan post-test.
    final rng = math.Random(widget.seed);
    _questions = [...ResearchInstruments.knowledgeTest]..shuffle(rng);
    _optionOrder = {
      for (final q in _questions)
        q.id: (List.generate(q.options.length, (i) => i)..shuffle(rng)),
    };
  }

  @override
  Widget build(BuildContext context) {
    final done = _answers.length == _questions.length;
    return StepScaffold(
      stepLabel: widget.stepLabel,
      title: widget.title,
      instruction:
          'Pilih satu jawaban yang paling tepat. Jika tidak tahu, pilih jawaban yang menurut Anda paling mungkin.',
      onNext: done ? () => widget.onSubmit(Map.of(_answers)) : null,
      pendingHint: '${_answers.length} dari ${_questions.length} soal terjawab',
      children: [
        for (var i = 0; i < _questions.length; i++)
          _Card(
            highlighted: _answers.containsKey(_questions[i].id),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${i + 1}. ${_questions[i].question}',
                  style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.4),
                ),
                const SizedBox(height: 10),
                for (final optIdx in _optionOrder[_questions[i].id]!)
                  _OptionTile(
                    text: _questions[i].options[optIdx],
                    selected: _answers[_questions[i].id] == optIdx,
                    onTap: () => setState(() => _answers[_questions[i].id] = optIdx),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _OptionTile extends StatelessWidget {
  final String text;
  final bool selected;
  final VoidCallback onTap;

  const _OptionTile({required this.text, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? AppTheme.primaryColor.withValues(alpha: 0.15)
                : AppTheme.surfaceElevated,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? AppTheme.primaryColor : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                size: 18,
                color: selected ? AppTheme.primaryColor : Colors.white38,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    color: selected ? Colors.white : Colors.white70,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Ringkasan hasil ─────────────────────────

class SessionResultView extends StatelessWidget {
  final StudySession session;

  const SessionResultView({super.key, required this.session});

  static String fmt(num? v, {int digits = 1, String suffix = ''}) =>
      v == null ? '—' : '${v.toStringAsFixed(digits)}$suffix';

  @override
  Widget build(BuildContext context) {
    final m = SessionMetrics.from(session);
    final voice = session.condition?.usesVoice ?? false;
    String yesNo(bool? b) => b == null ? '—' : (b ? 'Sesuai' : 'TIDAK sesuai');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _section('Cultural Understanding', Icons.school_outlined, [
          _metric('Skor pre-test', fmt(m.preScore)),
          _metric('Skor post-test', fmt(m.postScore)),
          _metric('Gain', '${fmt(m.gain, digits: 2)}  (${SessionMetrics.interpretGain(m.gain)})'),
        ]),
        _section('Cognitive Load', Icons.psychology_outlined, [
          _metric('Usaha mental Paas (1–9)', m.paas?.toString() ?? '—'),
          _metric('Rata-rata jeda berpikir', fmt(m.avgThinkTimeSec, suffix: ' dtk')),
          _metric('Permintaan klarifikasi', '${m.clarificationRequests}'),
          _metric('Input suara gagal/kosong', '${m.failedListens}'),
          _metric('Rata-rata waktu respons AI', fmt(m.avgAiLatencySec, suffix: ' dtk')),
        ]),
        _section('User Engagement', Icons.favorite_outline, [
          _metric('UES-SF total (1–5)', fmt(m.uesTotal, digits: 2)),
          _metric('  Focused Attention', fmt(m.uesSubscales['FA'], digits: 2), sub: true),
          _metric('  Perceived Usability', fmt(m.uesSubscales['PU'], digits: 2), sub: true),
          _metric('  Aesthetic Appeal', fmt(m.uesSubscales['AE'], digits: 2), sub: true),
          _metric('  Reward', fmt(m.uesSubscales['RW'], digits: 2), sub: true),
          _metric('Durasi sesi eksplorasi', fmt(m.arDurationSec == null ? null : m.arDurationSec! / 60, suffix: ' mnt')),
          _metric('Jumlah pertanyaan (suara / chip)',
              '${m.totalQuestions} (${m.voiceQuestions} / ${m.chipQuestions})'),
          _metric('Topeng dilihat / ditanyai', '${m.masksViewed} / ${m.masksExplored}'),
          _metric('Rata-rata kata per pertanyaan', fmt(m.avgQuestionWords)),
          _metric('Membuka riwayat dialog', '${m.historyOpens}×'),
          if (voice) ...[
            _metric('Suara didengar sampai selesai',
                '${m.ttsCompleted}/${m.ttsPlayed} (${fmt(m.ttsCompletionRate == null ? null : m.ttsCompletionRate! * 100, digits: 0, suffix: '%')})'),
            _metric('Putar ulang audio', '${m.audioReplays}×'),
          ],
        ]),
        _section('Kelayakan Perlakuan', Icons.fact_check_outlined, [
          _metric('Manipulation check', yesNo(m.manipulationCheckPassed)),
          _metric('Log sesuai kondisi', yesNo(m.logConsistent)),
          _metric('Kegagalan penyampaian jawaban', '${m.deliveryFailures}'),
        ]),
      ],
    );
  }

  Widget _section(String title, IconData icon, List<Widget> rows) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppTheme.primaryColor, size: 18),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  color: AppTheme.primaryColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...rows,
        ],
      ),
    );
  }

  Widget _metric(String label, String value, {bool sub = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: sub ? Colors.white38 : Colors.white70,
                fontSize: sub ? 12 : 13,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: sub ? Colors.white54 : Colors.white,
              fontSize: sub ? 12 : 13,
              fontWeight: sub ? FontWeight.normal : FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
