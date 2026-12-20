import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_1/research/research_dashboard_screen.dart';
import 'package:flutter_application_1/research/demo_data.dart';
import 'package:flutter_application_1/research/research_logger.dart';
import 'package:flutter_application_1/research/research_models.dart';

/// Memastikan sesi demo (aset) menghasilkan kembali CSV dummy yang dipakai
/// di BAB IV: setiap angka dihitung ulang oleh SessionMetrics dari log event.
void main() {
  final sessions = DemoData.parse(File(DemoData.assetPath).readAsStringSync());
  final csv = File('laporan/data_dummy_penelitian.csv')
      .readAsStringSync()
      .trim()
      .split(RegExp(r'\r?\n'));

  List<String> cells(String line) => line.split(',');

  test('60 sesi lengkap, 30 teks + 30 suara, semua perlakuan valid', () {
    expect(sessions, hasLength(60));
    expect(
      sessions.where((s) => s.condition == StudyCondition.text),
      hasLength(30),
    );
    expect(
      sessions.where((s) => s.condition == StudyCondition.voice),
      hasLength(30),
    );
    for (final s in sessions) {
      final m = SessionMetrics.from(s);
      expect(s.isComplete, isTrue, reason: s.participantId);
      expect(m.treatmentValid, isTrue, reason: s.participantId);
    }
  });

  test('ekspor CSV ringkasan dari log = data_dummy_penelitian.csv', () {
    final byId = {for (final s in sessions) s.participantId: s};
    final header = cells(csv.first);
    final pid = header.indexOf('participant_id');

    for (final line in csv.skip(1)) {
      final expected = cells(line);
      final session = byId[expected[pid]]!;
      final exported = ResearchLogger.instance
          .exportSummaryCsv([session])
          .split('\n');
      expect(cells(exported.first), header);
      final actual = cells(exported[1]);

      for (var i = 0; i < header.length; i++) {
        final e = expected[i], a = actual[i];
        final en = double.tryParse(e), an = double.tryParse(a);
        // CSV dummy menyimpan rata-rata UES dengan 2 desimal (mis. 3.670 vs 3.667).
        final same =
            e == a || (en != null && an != null && (en - an).abs() <= 0.0051);
        expect(
          same,
          isTrue,
          reason: '${expected[pid]} ${header[i]}: csv=$e, aplikasi=$a',
        );
      }
    }
  });

  testWidgets('mode demo menampilkan data dummy dan log event', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(420, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: ResearchDashboardScreen()));
    await tester.pumpAndSettle();
    expect(find.text('SESI (0)'), findsOneWidget);

    await tester.runAsync(() => DemoData.load());
    await tester.tap(find.byIcon(Icons.science_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Data Penelitian'), findsOneWidget);
    expect(find.text('SESI (60)'), findsOneWidget);
    expect(
      find.text('SESI BARU'),
      findsNothing,
    ); // tidak bisa menambah sesi di mode demo
    expect(find.byIcon(Icons.delete_outline), findsNothing);

    await tester.tap(find.text('R60'));
    await tester.pumpAndSettle();
    expect(find.text('RESPONDEN R60'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('LOG EVENT'), 300);
    await tester.tap(find.textContaining('LOG EVENT'));
    await tester.pumpAndSettle();
    expect(find.text('ar_start'), findsOneWidget);
  });
}
