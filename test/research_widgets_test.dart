import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/research/research_instruments.dart';
import 'package:flutter_application_1/research/research_widgets.dart';

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('PaasStep: tombol lanjut aktif setelah memilih dan mengirim nilai', (tester) async {
    int? submitted;
    await tester.pumpWidget(_host(PaasStep(stepLabel: 'Langkah 3', onSubmit: (v) => submitted = v)));

    expect(find.text('Sangat, sangat rendah'), findsOneWidget);
    await tester.tap(find.text('LANJUT'));
    expect(submitted, isNull); // belum memilih

    await tester.scrollUntilVisible(find.text('Tinggi'), 100);
    await tester.tap(find.text('Tinggi'));
    await tester.pump();
    await tester.tap(find.text('LANJUT'));
    expect(submitted, 7);
  });

  testWidgets('ChoiceStep: manipulation check harus dijawab lengkap', (tester) async {
    Map<String, int>? submitted;
    await tester.pumpWidget(_host(ChoiceStep(
      stepLabel: 'Langkah 6',
      title: 'Pemeriksaan',
      instruction: '',
      questions: ResearchInstruments.manipulationCheck.sublist(0, 2),
      onSubmit: (a) => submitted = a,
    )));

    await tester.tap(find.text('Suara'));
    await tester.pump();
    await tester.tap(find.text('LANJUT'));
    expect(submitted, isNull);

    await tester.tap(find.text('Ya, seluruhnya'));
    await tester.pump();
    await tester.tap(find.text('LANJUT'));
    expect(submitted, {'MC1': 1, 'MC2': 0});
  });
}
