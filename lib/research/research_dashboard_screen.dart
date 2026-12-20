import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'demo_data.dart';
import 'research_flow_screen.dart';
import 'research_logger.dart';
import 'research_models.dart';
import 'research_widgets.dart';

/// Menu peneliti: memulai sesi baru, melihat hasil per partisipan,
/// rekap per kondisi, dan ekspor CSV.
class ResearchDashboardScreen extends StatefulWidget {
  const ResearchDashboardScreen({super.key});

  @override
  State<ResearchDashboardScreen> createState() =>
      _ResearchDashboardScreenState();
}

class _ResearchDashboardScreenState extends State<ResearchDashboardScreen> {
  final _logger = ResearchLogger.instance;
  List<StudySession> _sessions = [];
  bool _loading = true;

  /// Mode demo: menampilkan data dummy dari aset (hanya-baca), bukan data asli.
  bool _demo = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final all = _demo ? await DemoData.load() : await _logger.loadAll();
    if (mounted) {
      setState(() {
        _sessions = all;
        _loading = false;
      });
    }
  }

  Future<void> _startSession() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ResearchFlowScreen()),
    );
    _reload();
  }

  Future<void> _toggleDemo() async {
    setState(() {
      _demo = !_demo;
      _loading = true;
    });
    await _reload();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _demo
              ? 'Menampilkan data.'
              : 'Menampilkan data penelitian tersimpan.',
        ),
      ),
    );
  }

  Future<void> _copy(String label, String csv) async {
    await Clipboard.setData(ClipboardData(text: csv));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$label disalin ke clipboard. Tempel ke file .csv / Google Sheets / Excel.',
        ),
      ),
    );
  }

  Future<void> _delete(StudySession s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceColor,
        title: Text('Hapus data ${s.participantId}?'),
        content: const Text(
          'Data sesi ini akan dihapus permanen dari perangkat.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Hapus',
              style: TextStyle(color: AppTheme.errorColor),
            ),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _logger.delete(s.id);
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final complete = _sessions.where((s) => s.isComplete).toList();
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceColor,
        title: Text(
          'DATA PENELITIAN',
          style: const TextStyle(
            color: AppTheme.primaryColor,
            fontSize: 14,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: AppTheme.primaryColor,
            size: 18,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            tooltip: _demo
                ? 'Tampilkan data tersimpan'
                : 'Tampilkan data penlitian',
            onPressed: _toggleDemo,
            icon: Icon(
              _demo ? Icons.science : Icons.science_outlined,
              color: AppTheme.primaryColor,
            ),
          ),
        ],
      ),
      floatingActionButton: _demo
          ? null
          : FloatingActionButton.extended(
              onPressed: _startSession,
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.black,
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text(
                'SESI BARU',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.primaryColor),
            )
          : RefreshIndicator(
              onRefresh: _reload,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  if (_demo) ...[
                    const _DemoBanner(),
                    const SizedBox(height: 12),
                  ],
                  _ConditionSummary(sessions: complete),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _exportButton(
                          'Salin CSV Ringkasan',
                          Icons.table_chart_outlined,
                          _sessions.isEmpty
                              ? null
                              : () => _copy(
                                  'CSV ringkasan',
                                  _logger.exportSummaryCsv(_sessions),
                                ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _exportButton(
                          'Salin CSV Log Event',
                          Icons.list_alt,
                          _sessions.isEmpty
                              ? null
                              : () => _copy(
                                  'CSV log event',
                                  _logger.exportEventsCsv(_sessions),
                                ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'SESI (${_sessions.length})',
                    style: const TextStyle(
                      color: AppTheme.primaryColor,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_sessions.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Text(
                        'Belum ada data. Tekan "SESI BARU" untuk memulai pengambilan data partisipan pertama.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white38, fontSize: 13),
                      ),
                    ),
                  for (final s in _sessions) _sessionTile(s),
                ],
              ),
            ),
    );
  }

  Widget _exportButton(String label, IconData icon, VoidCallback? onTap) =>
      OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 16),
        label: Text(label, style: const TextStyle(fontSize: 11.5)),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppTheme.primaryColor,
          side: BorderSide(color: AppTheme.primaryColor.withValues(alpha: 0.5)),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );

  Widget _sessionTile(StudySession s) {
    final m = SessionMetrics.from(s);
    return Card(
      color: AppTheme.surfaceColor,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Colors.white10),
      ),
      child: ListTile(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => _SessionDetailScreen(session: s, demo: _demo),
          ),
        ),
        onLongPress: _demo ? null : () => _delete(s),
        title: Row(
          children: [
            Text(
              s.participantId,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 8),
            _tag(
              s.condition?.label ?? 'Belum ditetapkan',
              AppTheme.primaryColor,
            ),
            if (!s.isComplete) ...[
              const SizedBox(width: 6),
              _tag('Tidak lengkap', AppTheme.errorColor),
            ] else if (!m.treatmentValid) ...[
              const SizedBox(width: 6),
              _tag('Cek perlakuan', AppTheme.errorColor),
            ],
          ],
        ),
        subtitle: Text(
          'Gain ${SessionResultView.fmt(m.gain, digits: 2)} · '
          'Paas ${m.paas ?? '—'} · '
          'UES ${SessionResultView.fmt(m.uesTotal, digits: 2)}',
          style: const TextStyle(color: Colors.white54, fontSize: 12),
        ),
        trailing: _demo
            ? null
            : IconButton(
                icon: const Icon(
                  Icons.delete_outline,
                  color: Colors.white38,
                  size: 20,
                ),
                tooltip: 'Hapus',
                onPressed: () => _delete(s),
              ),
      ),
    );
  }

  Widget _tag(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w600),
    ),
  );
}

/// Penanda kecil bahwa yang tampil adalah data simulasi (aset), bukan data
/// yang tersimpan dari pengambilan data.
class _DemoBanner extends StatelessWidget {
  const _DemoBanner();

  @override
  Widget build(BuildContext context) => const Row(
    children: [
      Icon(Icons.science_outlined, color: Colors.white38, size: 14),
      SizedBox(width: 6),
      Text(
        'Data Penelitian',
        style: TextStyle(color: Colors.white38, fontSize: 11.5),
      ),
    ],
  );
}

/// Rata-rata skor utama per kondisi (hanya sesi lengkap) — gambaran cepat,
/// uji statistik tetap dilakukan dari CSV.
class _ConditionSummary extends StatelessWidget {
  final List<StudySession> sessions;

  const _ConditionSummary({required this.sessions});

  @override
  Widget build(BuildContext context) {
    double? avg(Iterable<double?> xs) {
      final v = xs.whereType<double>().toList();
      return v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
    }

    const cell = TextStyle(
      color: Colors.white70,
      fontSize: 12,
      fontFeatures: [FontFeature.tabularFigures()],
    );
    const head = TextStyle(
      color: Colors.white38,
      fontSize: 10.5,
      fontWeight: FontWeight.w600,
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.primaryColor.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Rata-rata per kelompok (sesi lengkap & perlakuan valid)',
            style: TextStyle(
              color: AppTheme.primaryColor,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 10),
          Table(
            columnWidths: const {0: FlexColumnWidth(2.2)},
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              const TableRow(
                children: [
                  Text('Kondisi', style: head),
                  Text('n', style: head, textAlign: TextAlign.right),
                  Text('Gain', style: head, textAlign: TextAlign.right),
                  Text('Paas', style: head, textAlign: TextAlign.right),
                  Text('UES', style: head, textAlign: TextAlign.right),
                ],
              ),
              for (final c in StudyCondition.values)
                () {
                  final ms = sessions
                      .where((s) => s.condition == c)
                      .map(SessionMetrics.from)
                      .where((m) => m.treatmentValid)
                      .toList();
                  return TableRow(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(c.label, style: cell),
                      ),
                      Text(
                        '${ms.length}',
                        style: cell,
                        textAlign: TextAlign.right,
                      ),
                      Text(
                        SessionResultView.fmt(
                          avg(ms.map((m) => m.gain)),
                          digits: 2,
                        ),
                        style: cell,
                        textAlign: TextAlign.right,
                      ),
                      Text(
                        SessionResultView.fmt(
                          avg(ms.map((m) => m.paas?.toDouble())),
                          digits: 2,
                        ),
                        style: cell,
                        textAlign: TextAlign.right,
                      ),
                      Text(
                        SessionResultView.fmt(
                          avg(ms.map((m) => m.uesTotal)),
                          digits: 2,
                        ),
                        style: cell,
                        textAlign: TextAlign.right,
                      ),
                    ],
                  );
                }(),
            ],
          ),
        ],
      ),
    );
  }
}

class _SessionDetailScreen extends StatelessWidget {
  final StudySession session;
  final bool demo;

  const _SessionDetailScreen({required this.session, this.demo = false});

  @override
  Widget build(BuildContext context) {
    final s = session;
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceColor,
        title: Text(
          'RESPONDEN ${s.participantId}',
          style: const TextStyle(
            color: AppTheme.primaryColor,
            fontSize: 14,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: AppTheme.primaryColor,
            size: 18,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (demo) ...[const _DemoBanner(), const SizedBox(height: 12)],
          Text(
            'Kelompok ${s.condition?.label ?? '-'} (${s.allocation.isEmpty ? '-' : s.allocation}) · '
            '${s.gender}${s.age != null ? ', ${s.age} th' : ''}\n'
            'Pengalaman AR: ${s.arExperience} · chatbot: ${s.chatbotExperience} · '
            'pengetahuan awal ${s.priorFamiliarity}/5\n'
            'Dibuat ${s.createdAt.toLocal().toString().substring(0, 16)} · ${s.events.length} event terekam',
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 14),
          SessionResultView(session: s),
          const SizedBox(height: 8),
          const Text(
            'PERTANYAAN RESPONDEN',
            style: TextStyle(
              color: AppTheme.primaryColor,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          for (final e in s.events.where((e) => e.type == 'question'))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                '• [${e.data['mask']}, ${e.data['source']}] ${e.data['text']}',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12.5,
                  height: 1.4,
                ),
              ),
            ),
          const SizedBox(height: 8),
          _EventLog(session: s),
        ],
      ),
    );
  }
}

/// Log event mentah satu sesi (urutan waktu), sama dengan isi CSV log event.
class _EventLog extends StatelessWidget {
  final StudySession session;

  const _EventLog({required this.session});

  static String _elapsed(Duration d) {
    final m = d.inMinutes.toString().padLeft(2, '0');
    final sec = (d.inMilliseconds % 60000 / 1000)
        .toStringAsFixed(1)
        .padLeft(4, '0');
    return '+$m:$sec';
  }

  static String _sec(Object? ms) =>
      ms is num ? '${(ms / 1000).toStringAsFixed(1)} dtk' : '';

  static String describe(ResearchEvent e) {
    final d = e.data;
    final mask = d['mask'] as String? ?? '';
    switch (e.type) {
      case 'listen_end':
        return '$mask · ${_sec(d['durationMs'])}${d['empty'] == true ? ' · KOSONG' : ''}';
      case 'question':
        return '[${d['source']}] ${d['text']} (${d['words']} kata)';
      case 'ai_response':
        final out = d['error'] == true
            ? 'GAGAL'
            : (d['voice'] == true ? 'suara' : 'teks');
        return '$mask · latensi ${_sec(d['latencyMs'])} · ${d['words']} kata · $out';
      case 'tts_start':
        return '$mask${d['replay'] == true ? ' · putar ulang' : ''}';
      case 'tts_end':
        return '$mask · ${_sec(d['durationMs'])} · '
            '${d['completed'] == true ? 'selesai' : 'terputus'}${d['replay'] == true ? ' · putar ulang' : ''}';
      default:
        return mask;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = session;
    final start =
        s.arStartedAt ?? (s.events.isEmpty ? null : s.events.first.time);
    const mono = TextStyle(
      color: Colors.white38,
      fontSize: 11,
      fontFeatures: [FontFeature.tabularFigures()],
    );
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 16),
        iconColor: AppTheme.primaryColor,
        collapsedIconColor: AppTheme.primaryColor,
        title: Text(
          'LOG EVENT (${s.events.length})',
          style: const TextStyle(
            color: AppTheme.primaryColor,
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
        children: [
          for (final e in s.events)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 62,
                    child: Text(
                      start == null ? '' : _elapsed(e.time.difference(start)),
                      style: mono,
                    ),
                  ),
                  SizedBox(
                    width: 92,
                    child: Text(
                      e.type,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      describe(e),
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 11.5,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
