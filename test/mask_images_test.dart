import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/models/balinese_mask.dart';
import 'package:flutter_application_1/widgets/model3d_viewer_widget.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('semua topeng punya foto yang bisa dimuat dari aset', () async {
    for (final m in BalineseMask.sampleMasks) {
      expect(m.hasImage, isTrue, reason: m.id);
      expect(m.hasModel3D, isFalse, reason: m.id); // 3D dinonaktifkan sementara
      final data = await rootBundle.load(m.imageAssetPath);
      expect(data.lengthInBytes, greaterThan(1000), reason: m.imageAssetPath);
    }
  });

  testWidgets('viewer menampilkan foto, bukan ModelViewer', (tester) async {
    final mask = BalineseMask.sampleMasks.first;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Model3DViewerWidget(mask: mask, height: 260),
      ),
    );
    expect(find.byType(MaskPhoto), findsOneWidget);
    expect(find.text('Foto topeng'), findsOneWidget);
  });
}
