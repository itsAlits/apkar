import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'research_models.dart';

/// Penempatan kelompok dengan block randomization (Subbab 3.5.2.4).
///
/// Daftar alokasi disusun SEBELUM eksperimen dalam blok berukuran 4
/// (2 teks + 2 suara dalam urutan acak) dan disimpan di perangkat. Setiap
/// responden yang selesai pre-test mengambil alokasi berikutnya, sehingga
/// jumlah kedua kelompok selalu seimbang pada setiap kelipatan 4 responden.
class BlockRandomizer {
  BlockRandomizer._();
  static final BlockRandomizer instance = BlockRandomizer._();

  static const int blockSize = 4;

  /// Jumlah blok yang disiapkan sekaligus (16 × 4 = 64 alokasi, cukup untuk
  /// target 60 responden + cadangan). Daftar diperpanjang otomatis bila habis.
  static const int initialBlocks = 16;

  static const String _listKey = 'research_alloc_list_v1';
  static const String _pointerKey = 'research_alloc_pointer_v1';

  /// Satu blok: 2 teks + 2 suara dalam urutan acak.
  static List<StudyCondition> makeBlock(Random rng) => [
        for (var i = 0; i < blockSize ~/ 2; i++) ...[
          StudyCondition.text,
          StudyCondition.voice,
        ],
      ]..shuffle(rng);

  static List<StudyCondition> makeSequence(int blocks, Random rng) =>
      [for (var b = 0; b < blocks; b++) ...makeBlock(rng)];

  Future<List<StudyCondition>> _loadList(SharedPreferences prefs) async {
    final codes = prefs.getStringList(_listKey);
    if (codes != null && codes.isNotEmpty) {
      return codes.map(StudyCondition.fromCode).whereType<StudyCondition>().toList();
    }
    final list = makeSequence(initialBlocks, Random.secure());
    await prefs.setStringList(_listKey, list.map((c) => c.code).toList());
    await prefs.setInt(_pointerKey, 0);
    return list;
  }

  /// Ambil alokasi berikutnya dan majukan penunjuk daftar.
  Future<StudyCondition> next() async {
    final prefs = await SharedPreferences.getInstance();
    var list = await _loadList(prefs);
    final pointer = prefs.getInt(_pointerKey) ?? 0;
    if (pointer >= list.length) {
      list = [...list, ...makeSequence(initialBlocks, Random.secure())];
      await prefs.setStringList(_listKey, list.map((c) => c.code).toList());
    }
    await prefs.setInt(_pointerKey, pointer + 1);
    return list[pointer];
  }

  /// Jumlah alokasi yang sudah dipakai.
  Future<int> used() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_pointerKey) ?? 0;
  }

  /// Seluruh daftar alokasi (untuk lampiran/dokumentasi penelitian).
  Future<List<StudyCondition>> sequence() async =>
      _loadList(await SharedPreferences.getInstance());
}
