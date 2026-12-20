import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../screens/ar_screen.dart';
import '../services/openai_service.dart';
import '../theme/app_theme.dart';
import 'block_randomizer.dart';
import 'research_instruments.dart';
import 'research_logger.dart';
import 'research_models.dart';
import 'research_widgets.dart';

enum _Step {
  setup,
  preTest,
  briefing,
  paas,
  postTest,
  ues,
  manipulationCheck,
  result,
}

/// Alur satu sesi penelitian untuk satu responden (Tabel 3.18):
/// Persetujuan & data demografis → Pre-test → Penempatan kelompok (block
/// randomization) → Pengenalan tugas → Sesi eksplorasi AR (log interaksi) →
/// Skala usaha mental Paas → Post-test → UES-SF → Manipulation check.
class ResearchFlowScreen extends StatefulWidget {
  const ResearchFlowScreen({super.key});

  @override
  State<ResearchFlowScreen> createState() => _ResearchFlowScreenState();
}

class _ResearchFlowScreenState extends State<ResearchFlowScreen> {
  final _logger = ResearchLogger.instance;
  _Step _step = _Step.setup;
  StudySession? _session;

  String _label(_Step s) {
    final visible = _Step.values.where((e) => e != _Step.setup && e != _Step.result).toList();
    final i = visible.indexOf(s);
    return 'Langkah ${i + 1} dari ${visible.length}';
  }

  Future<void> _advance() async {
    final next = _Step.values[_step.index + 1];
    final s = _session;
    // Penempatan kelompok dilakukan setelah pre-test (Tabel 3.18 tahap 4).
    if (next == _Step.briefing && s != null && s.condition == null) {
      s.condition = await BlockRandomizer.instance.next();
      s.allocation = 'blok';
    }
    await _logger.saveActive();
    if (next == _Step.result) await _logger.complete();
    if (mounted) setState(() => _step = next);
  }

  Future<bool> _confirmAbort() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceColor,
        title: const Text('Hentikan sesi penelitian?'),
        content: const Text(
          'Data yang sudah terisi tetap disimpan sebagai sesi TIDAK LENGKAP '
          'dan dapat dihapus dari menu Data Penelitian.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Lanjutkan sesi')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hentikan', style: TextStyle(color: AppTheme.errorColor)),
          ),
        ],
      ),
    );
    if (ok != true) return false;
    if (_session != null) {
      await _logger.saveActive();
      _logger.abandon();
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final canLeave = _step == _Step.setup || _step == _Step.result;
    return PopScope(
      canPop: canLeave,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _confirmAbort()) nav.pop();
      },
      child: Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        appBar: AppBar(
          backgroundColor: AppTheme.surfaceColor,
          title: Text(
            _session == null ? 'SESI PENELITIAN' : 'RESPONDEN ${_session!.participantId}',
            style: const TextStyle(
              color: AppTheme.primaryColor,
              fontSize: 14,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
            ),
          ),
          leading: IconButton(
            icon: Icon(canLeave ? Icons.arrow_back_ios_new : Icons.close,
                color: AppTheme.primaryColor, size: 18),
            onPressed: () => Navigator.maybePop(context),
          ),
        ),
        body: _buildStep(),
      ),
    );
  }

  Widget _buildStep() {
    final s = _session;
    switch (_step) {
      case _Step.setup:
        return _SetupStep(onStart: (session) {
          _logger.begin(session);
          setState(() => _session = session);
          _advance();
        });
      case _Step.preTest:
        return KnowledgeTestStep(
          key: const ValueKey('pre'),
          stepLabel: _label(_step),
          title: 'Pre-test Cultural Understanding',
          seed: s!.id.hashCode,
          onSubmit: (a) {
            s.preTest = a;
            _advance();
          },
        );
      case _Step.briefing:
        return _BriefingStep(
          stepLabel: _label(_step),
          condition: s!.condition!,
          onStart: _runArSession,
        );
      case _Step.paas:
        return PaasStep(
          stepLabel: _label(_step),
          onSubmit: (v) {
            s!.paas = v;
            _advance();
          },
        );
      case _Step.postTest:
        return KnowledgeTestStep(
          key: const ValueKey('post'),
          stepLabel: _label(_step),
          title: 'Post-test Cultural Understanding',
          seed: s!.id.hashCode + 1,
          onSubmit: (a) {
            s.postTest = a;
            _advance();
          },
        );
      case _Step.ues:
        return LikertStep(
          key: const ValueKey('ues'),
          stepLabel: _label(_step),
          title: 'Keterlibatan Pengguna (UES-SF)',
          instruction: 'Pikirkan pengalaman Anda menggunakan Taksu AR, lalu nilai setiap pernyataan.',
          items: ResearchInstruments.uesSf,
          onSubmit: (a) {
            s!.ues = a;
            _advance();
          },
        );
      case _Step.manipulationCheck:
        return ChoiceStep(
          stepLabel: _label(_step),
          title: 'Pemeriksaan Penyampaian Jawaban',
          instruction: 'Jawablah sesuai pengalaman Anda selama sesi eksplorasi tadi.',
          questions: ResearchInstruments.manipulationCheck,
          onSubmit: (a) {
            s!.manipulationCheck = a;
            _advance();
          },
        );
      case _Step.result:
        return _ResultStep(session: s!);
    }
  }

  Future<void> _runArSession() async {
    _logger.startAr();
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ARScreen(studyMode: true)),
    );
    await _logger.endAr();
    if (mounted) await _advance();
  }
}

// ───────────────────────── Langkah: data partisipan ─────────────────────────

class _SetupStep extends StatefulWidget {
  final ValueChanged<StudySession> onStart;

  const _SetupStep({required this.onStart});

  @override
  State<_SetupStep> createState() => _SetupStepState();
}

class _SetupStepState extends State<_SetupStep> {
  static const int minAge = 18;
  static const int maxAge = 25;

  final _idCtrl = TextEditingController();
  final _ageCtrl = TextEditingController();
  String _gender = '';
  String _arExperience = '';
  String _chatbotExperience = '';
  int _familiarity = 0;

  /// `null` = block randomization setelah pre-test (bawaan); selain itu
  /// kondisi ditetapkan manual (hanya untuk pilot study / uji coba).
  StudyCondition? _manualCondition;
  bool _manualMode = false;
  bool _consent = false;
  bool _eligible = false;
  bool _apiKeyMissing = false;
  String? _error;
  int _allocUsed = 0;
  Map<StudyCondition, int> _completedPerCondition = {};

  @override
  void initState() {
    super.initState();
    _loadContext();
  }

  Future<void> _loadContext() async {
    final key = await OpenAIService().getApiKey();
    final sessions = await ResearchLogger.instance.loadAll();
    final used = await BlockRandomizer.instance.used();
    if (!mounted) return;
    setState(() {
      _apiKeyMissing = key.isEmpty;
      _allocUsed = used;
      _completedPerCondition = {
        for (final c in StudyCondition.values)
          c: sessions.where((s) => s.isComplete && s.condition == c).length,
      };
    });
  }

  @override
  void dispose() {
    _idCtrl.dispose();
    _ageCtrl.dispose();
    super.dispose();
  }

  bool get _valid =>
      _idCtrl.text.trim().isNotEmpty &&
      _ageCtrl.text.trim().isNotEmpty &&
      _gender.isNotEmpty &&
      _arExperience.isNotEmpty &&
      _chatbotExperience.isNotEmpty &&
      _familiarity > 0 &&
      (!_manualMode || _manualCondition != null) &&
      _consent &&
      _eligible;

  Future<void> _start() async {
    final pid = _idCtrl.text.trim().toUpperCase();
    final age = int.tryParse(_ageCtrl.text.trim());
    if (age == null || age < minAge || age > maxAge) {
      setState(() => _error = 'Usia di luar kriteria inklusi ($minAge–$maxAge tahun).');
      return;
    }
    if (await ResearchLogger.instance.participantExists(pid)) {
      setState(() => _error = 'Kode responden "$pid" sudah dipakai. Gunakan kode lain.');
      return;
    }
    final now = DateTime.now();
    widget.onStart(StudySession(
      id: '${pid}_${now.millisecondsSinceEpoch}',
      participantId: pid,
      condition: _manualMode ? _manualCondition : null,
      allocation: _manualMode ? 'manual' : '',
      age: age,
      gender: _gender,
      arExperience: _arExperience,
      chatbotExperience: _chatbotExperience,
      priorFamiliarity: _familiarity,
      createdAt: now,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return StepScaffold(
      stepLabel: 'Persiapan',
      title: 'Persetujuan & Data Responden',
      instruction: 'Diisi bersama responden sebelum pre-test. Gunakan kode anonim (mis. R01), bukan nama.',
      buttonLabel: 'MULAI PRE-TEST',
      onNext: _valid ? _start : null,
      pendingHint: 'Lengkapi semua isian, persetujuan, dan kriteria responden',
      children: [
        if (_apiKeyMissing)
          _notice(
            'OpenAI API Key belum diisi. AI akan memakai jawaban demo yang terbatas, '
            'sehingga data tidak valid untuk penelitian. Isi API Key di Pengaturan terlebih dahulu.',
          ),
        _field('Kode responden', TextField(
          controller: _idCtrl,
          textCapitalization: TextCapitalization.characters,
          onChanged: (_) => setState(() => _error = null),
          decoration: _inputDecoration('R01'),
        )),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(_error!, style: const TextStyle(color: AppTheme.errorColor, fontSize: 12)),
          ),
        _field('Usia ($minAge–$maxAge tahun)', TextField(
          controller: _ageCtrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (_) => setState(() => _error = null),
          decoration: _inputDecoration('21'),
        )),
        _field('Jenis kelamin', _choices(
          const ['Laki-laki', 'Perempuan', 'Tidak menjawab'],
          _gender,
          (v) => setState(() => _gender = v),
        )),
        _field('Pernah menggunakan aplikasi Augmented Reality?', _choices(
          const ['Pernah', 'Belum'],
          _arExperience,
          (v) => setState(() => _arExperience = v),
        )),
        _field('Pernah menggunakan chatbot/asisten AI?', _choices(
          const ['Pernah', 'Belum'],
          _chatbotExperience,
          (v) => setState(() => _chatbotExperience = v),
        )),
        _field('Seberapa jauh pengetahuan Anda tentang Topeng Bali sebelumnya?', Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _choices(
              const ['1', '2', '3', '4', '5'],
              _familiarity == 0 ? '' : '$_familiarity',
              (v) => setState(() => _familiarity = int.parse(v)),
            ),
            const SizedBox(height: 4),
            const Text('1 = tidak tahu sama sekali · 5 = sangat paham',
                style: TextStyle(color: Colors.white38, fontSize: 11)),
          ],
        )),
        _field('Penempatan kelompok', _allocationPicker()),
        _checkbox(
          _consent,
          () => setState(() => _consent = !_consent),
          'Responden telah menerima penjelasan penelitian dan menyetujui bahwa '
          'interaksinya (pertanyaan, waktu, jawaban kuesioner) direkam secara anonim.',
        ),
        const SizedBox(height: 10),
        _checkbox(
          _eligible,
          () => setState(() => _eligible = !_eligible),
          'Responden memahami bahasa Indonesia, tidak memiliki keahlian profesional tentang '
          'Topeng Bali, tidak memiliki gangguan pendengaran/penglihatan yang tidak terkompensasi, '
          'dan belum pernah mengikuti evaluasi formatif atau pilot study.',
        ),
      ],
    );
  }

  Widget _allocationPicker() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _choices(
            const ['Block randomization', 'Manual (pilot/uji coba)'],
            _manualMode ? 'Manual (pilot/uji coba)' : 'Block randomization',
            (v) => setState(() {
              _manualMode = v.startsWith('Manual');
              if (!_manualMode) _manualCondition = null;
            }),
          ),
          const SizedBox(height: 8),
          if (!_manualMode)
            Text(
              'Kelompok (teks/suara) ditetapkan otomatis SETELAH pre-test dari daftar acak '
              'berblok 4 (2 teks + 2 suara). Alokasi terpakai: $_allocUsed · '
              'Sesi lengkap: Teks ${_completedPerCondition[StudyCondition.text] ?? 0}, '
              'Suara ${_completedPerCondition[StudyCondition.voice] ?? 0}.',
              style: const TextStyle(color: Colors.white54, fontSize: 11.5, height: 1.4),
            )
          else
            for (final c in StudyCondition.values) _conditionTile(c),
        ],
      );

  Widget _checkbox(bool value, VoidCallback onTap, String text) => GestureDetector(
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              value ? Icons.check_box : Icons.check_box_outline_blank,
              color: value ? AppTheme.primaryColor : Colors.white38,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.4),
              ),
            ),
          ],
        ),
      );

  Widget _notice(String text) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppTheme.errorColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.errorColor.withValues(alpha: 0.5)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.warning_amber_rounded, color: AppTheme.errorColor, size: 18),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.4))),
          ],
        ),
      );

  Widget _field(String label, Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            child,
          ],
        ),
      );

  InputDecoration _inputDecoration(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.white24),
        filled: true,
        fillColor: AppTheme.surfaceColor,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppTheme.primaryColor.withValues(alpha: 0.3)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppTheme.primaryColor.withValues(alpha: 0.3)),
        ),
      );

  Widget _choices(List<String> options, String selected, ValueChanged<String> onSelect) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final o in options)
            ChoiceChip(
              label: Text(o),
              selected: selected == o,
              onSelected: (_) => onSelect(o),
              selectedColor: AppTheme.primaryColor,
              backgroundColor: AppTheme.surfaceColor,
              labelStyle: TextStyle(color: selected == o ? Colors.black : Colors.white70),
              showCheckmark: false,
            ),
        ],
      );

  Widget _conditionTile(StudyCondition c) {
    final selected = _manualCondition == c;
    return GestureDetector(
      onTap: () => setState(() => _manualCondition = c),
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primaryColor.withValues(alpha: 0.12) : AppTheme.surfaceColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? AppTheme.primaryColor : Colors.white10),
        ),
        child: Row(
          children: [
            Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
                size: 18, color: selected ? AppTheme.primaryColor : Colors.white38),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  Text(c.description, style: const TextStyle(color: Colors.white54, fontSize: 11.5)),
                ],
              ),
            ),
            Text('${_completedPerCondition[c] ?? 0} sesi',
                style: const TextStyle(color: Colors.white38, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── Langkah: instruksi sesi AR ─────────────────────────

class _BriefingStep extends StatelessWidget {
  final String stepLabel;
  final StudyCondition condition;
  final VoidCallback onStart;

  const _BriefingStep({required this.stepLabel, required this.condition, required this.onStart});

  @override
  Widget build(BuildContext context) {
    final modality = switch (condition) {
      StudyCondition.voice =>
        'Taksu AR akan menjawab dengan SUARA. Dengarkan baik-baik; tekan tombol ⟳ '
            'di samping mikrofon bila ingin mendengar jawaban terakhir sekali lagi.',
      StudyCondition.text => 'Taksu AR akan menjawab dengan TEKS di layar. Bacalah dengan saksama.',
    };
    return StepScaffold(
      stepLabel: stepLabel,
      title: 'Tugas Eksplorasi AR',
      buttonLabel: 'MULAI SESI AR',
      onNext: onStart,
      children: [
        for (final (i, t) in [
          'Arahkan kamera hingga topeng tampil, lalu amati objek dari beberapa arah.',
          'Jelajahi minimal 3 topeng berbeda melalui tombol ⇄ di kanan atas.',
          'Untuk setiap topeng, tanyakan karakter tokoh, fungsi, makna/simbol, dan konteks '
              'penggunaannya dengan tombol mikrofon (atau pertanyaan cepat bila kesulitan berbicara).',
          modality,
          'Sesi berlangsung sekitar 15–20 menit. Tekan "Selesai" di bagian atas layar bila sudah cukup; '
              'setelah itu Anda mengisi skala usaha mental, post-test, dan kuesioner.',
        ].indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor: AppTheme.primaryColor,
                  child: Text('${i + 1}',
                      style: const TextStyle(color: Colors.black, fontSize: 12, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(t, style: const TextStyle(color: Colors.white70, fontSize: 13.5, height: 1.45))),
              ],
            ),
          ),
      ],
    );
  }
}

// ───────────────────────── Langkah: hasil ─────────────────────────

class _ResultStep extends StatelessWidget {
  final StudySession session;

  const _ResultStep({required this.session});

  @override
  Widget build(BuildContext context) {
    return StepScaffold(
      stepLabel: 'Selesai',
      title: 'Terima kasih!',
      instruction:
          'Data responden ${session.participantId} (kelompok ${session.condition?.label ?? '-'}) telah disimpan. '
          'Serahkan perangkat kembali kepada peneliti.',
      buttonLabel: 'KEMBALI',
      onNext: () => Navigator.pop(context),
      children: [SessionResultView(session: session)],
    );
  }
}
