import 'dart:convert';

import 'package:flutter/services.dart';

import 'research_models.dart';

/// Data demo (DUMMY) untuk presentasi ujian kelayakan.
///
/// Sesi dibangun dari `laporan/data_dummy_penelitian.csv` oleh
/// `laporan/buat_sesi_demo.py`, lengkap dengan log event, sehingga dasbor,
/// detail responden, dan ekspor CSV bekerja persis seperti data asli.
/// Data ini hanya dibaca dari aset aplikasi: tidak pernah disimpan ke
/// penyimpanan sesi penelitian dan tidak tercampur dengan data asli.
class DemoData {
  DemoData._();

  static const String assetPath = 'assets/demo/sesi_dummy.json';

  static List<StudySession>? _cache;

  static List<StudySession> parse(String raw) {
    final list = jsonDecode(raw) as List;
    return list
        .map((e) => StudySession.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  static Future<List<StudySession>> load() async =>
      _cache ??= parse(await rootBundle.loadString(assetPath));
}
