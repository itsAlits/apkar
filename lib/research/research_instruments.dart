/// Instrumen pengukuran penelitian (Tabel 3.14 laporan tesis).
///
/// Tiga variabel dependen:
///   1. Cognitive load         → skala usaha mental Paas (1–9) + indikator log
///   2. User engagement        → UES-SF (O'Brien dkk., 2018) + indikator log
///   3. Cultural understanding → tes pilihan ganda pre-test & post-test (gain)
///
/// Ditambah manipulation check (Subbab 3.5.2.7) untuk memverifikasi bahwa
/// modalitas yang diterima responden sesuai kondisinya.
///
/// CATATAN: Terjemahan item UES-SF serta butir soal tes pengetahuan perlu
/// divalidasi (validitas isi oleh ahli + uji reliabilitas) sebelum
/// pengambilan data utama.
library;

class LikertItem {
  final String id;
  final String text;
  final String subscale;
  final bool reversed;

  const LikertItem(this.id, this.text, this.subscale, {this.reversed = false});
}

class KnowledgeQuestion {
  final String id;
  final String maskId; // topeng terkait ('umum' bila lintas topeng)
  final String level; // taksonomi Bloom: C1 mengingat, C2 memahami, C4 menganalisis
  final String question;
  final List<String> options;
  final int correctIndex;

  const KnowledgeQuestion({
    required this.id,
    required this.maskId,
    required this.level,
    required this.question,
    required this.options,
    required this.correctIndex,
  });
}

/// Pertanyaan pilihan tunggal (dipakai untuk manipulation check).
class ChoiceQuestion {
  final String id;
  final String question;
  final List<String> options;

  const ChoiceQuestion(this.id, this.question, this.options);
}

class ResearchInstruments {
  ResearchInstruments._();

  // ─────────────────── Skala Usaha Mental Paas (1992) ───────────────────
  // Satu butir, 9 poin. Diisi segera setelah sesi eksplorasi, sebelum
  // post-test (Subbab 3.5.2.6).
  static const String paasQuestion =
      'Seberapa besar usaha mental yang Anda keluarkan selama mengeksplorasi '
      'Topeng Bali dan memahami jawaban sistem tadi?';

  static const List<String> paasLabels = [
    'Sangat, sangat rendah',
    'Sangat rendah',
    'Rendah',
    'Agak rendah',
    'Tidak rendah maupun tinggi',
    'Agak tinggi',
    'Tinggi',
    'Sangat tinggi',
    'Sangat, sangat tinggi',
  ];

  // ─────────────────── User Engagement Scale – Short Form ───────────────────
  // 12 item, Likert 1–5. Subskala: FA, PU (reverse), AE, RW.
  static const List<LikertItem> uesSf = [
    LikertItem('FA1', 'Saya tenggelam dalam pengalaman ini.', 'FA'),
    LikertItem('FA2', 'Waktu yang saya habiskan menggunakan aplikasi ini terasa berlalu begitu saja.', 'FA'),
    LikertItem('FA3', 'Saya larut dalam pengalaman ini.', 'FA'),
    LikertItem('PU1', 'Saya merasa frustrasi saat menggunakan aplikasi ini.', 'PU', reversed: true),
    LikertItem('PU2', 'Saya merasa aplikasi ini membingungkan untuk digunakan.', 'PU', reversed: true),
    LikertItem('PU3', 'Menggunakan aplikasi ini terasa melelahkan.', 'PU', reversed: true),
    LikertItem('AE1', 'Aplikasi ini menarik.', 'AE'),
    LikertItem('AE2', 'Tampilan aplikasi ini indah secara estetika.', 'AE'),
    LikertItem('AE3', 'Aplikasi ini memikat indra saya.', 'AE'),
    LikertItem('RW1', 'Menggunakan aplikasi ini bermanfaat.', 'RW'),
    LikertItem('RW2', 'Pengalaman saya menggunakan aplikasi ini berharga.', 'RW'),
    LikertItem('RW3', 'Saya merasa tertarik dengan pengalaman ini.', 'RW'),
  ];

  static const List<String> likertLabels = [
    'Sangat tidak setuju',
    'Tidak setuju',
    'Netral',
    'Setuju',
    'Sangat setuju',
  ];

  // ─────────────────── Manipulation Check (Subbab 3.5.2.7) ───────────────────
  /// Indeks opsi MC1 yang sesuai kondisi, dan opsi "Tidak" pada MC3.
  static const int mcModalityText = 0;
  static const int mcModalityVoice = 1;
  static const int mcNo = 0;

  static const List<ChoiceQuestion> manipulationCheck = [
    ChoiceQuestion(
      'MC1',
      'Dalam bentuk apa jawaban sistem disampaikan kepada Anda?',
      ['Teks di layar', 'Suara', 'Teks dan suara', 'Tidak yakin'],
    ),
    ChoiceQuestion(
      'MC2',
      'Apakah seluruh jawaban sistem dapat Anda terima dengan jelas?',
      ['Ya, seluruhnya', 'Sebagian', 'Tidak'],
    ),
    ChoiceQuestion(
      'MC3',
      'Apakah jawaban pernah muncul dalam bentuk lain, misalnya teks muncul '
          'padahal jawaban berupa suara, atau suara terdengar padahal jawaban berupa teks?',
      ['Tidak', 'Ya'],
    ),
    ChoiceQuestion(
      'MC4',
      'Apakah pernah terjadi kegagalan penyampaian jawaban (jawaban tidak muncul atau tidak terdengar)?',
      ['Tidak pernah', '1–2 kali', 'Lebih dari 2 kali'],
    ),
    ChoiceQuestion(
      'MC5',
      'Apakah Anda menggunakan fitur putar ulang audio?',
      ['Ya', 'Tidak', 'Fitur tidak tersedia'],
    ),
  ];

  // ───────────── Tes Pengetahuan Budaya (pre-test = post-test) ─────────────
  // Disusun dari konten budaya yang disampaikan aplikasi (balinese_mask.dart).
  static const List<KnowledgeQuestion> knowledgeTest = [
    KnowledgeQuestion(
      id: 'K01',
      maskId: 'umum',
      level: 'C1',
      question: 'Jenis kayu yang umum dipakai untuk memahat topeng sakral Bali adalah…',
      options: ['Kayu Jati', 'Kayu Pule', 'Kayu Cendana', 'Kayu Mahoni'],
      correctIndex: 1,
    ),
    KnowledgeQuestion(
      id: 'K02',
      maskId: 'barong',
      level: 'C2',
      question: 'Konsep keseimbangan antara kebaikan dan keburukan yang dilambangkan oleh Barong dan Rangda disebut…',
      options: ['Tri Hita Karana', 'Rwa Bhineda', 'Tat Twam Asi', 'Karma Phala'],
      correctIndex: 1,
    ),
    KnowledgeQuestion(
      id: 'K03',
      maskId: 'barong',
      level: 'C1',
      question: 'Barong Ket dipuja oleh masyarakat Bali sebagai…',
      options: [
        'Penari penutup upacara',
        'Pelindung spiritual desa dari marabahaya',
        'Penerjemah sabda raja',
        'Panglima perang kerajaan',
      ],
      correctIndex: 1,
    ),
    KnowledgeQuestion(
      id: 'K04',
      maskId: 'rangda',
      level: 'C1',
      question: 'Dalam kepercayaan Bali, Rangda merupakan manifestasi dari…',
      options: ['Dewi Sri', 'Dewi Durga', 'Dewi Saraswati', 'Dewi Danu'],
      correctIndex: 1,
    ),
    KnowledgeQuestion(
      id: 'K05',
      maskId: 'rangda',
      level: 'C1',
      question: 'Kisah yang berkaitan erat dengan tokoh Rangda adalah…',
      options: ['Ramayana', 'Calonarang', 'Mahabharata', 'Panji'],
      correctIndex: 1,
    ),
    KnowledgeQuestion(
      id: 'K06',
      maskId: 'sidhakarya',
      level: 'C2',
      question: 'Nama "Sidhakarya" bermakna…',
      options: [
        'Penari yang sakti',
        'Upacara (karya) telah berhasil dengan sempurna',
        'Pelindung desa dari leak',
        'Raja yang bijaksana',
      ],
      correctIndex: 1,
    ),
    KnowledgeQuestion(
      id: 'K07',
      maskId: 'sidhakarya',
      level: 'C2',
      question: 'Mengapa sebuah upacara dianggap belum lengkap tanpa pementasan Topeng Sidhakarya?',
      options: [
        'Karena berfungsi sebagai hiburan penutup',
        'Karena menandai yadnya telah berhasil dan direstui Ida Sang Hyang Widhi',
        'Karena bertugas mengusir roh jahat dari pura',
        'Karena menceritakan silsilah raja-raja Bali',
      ],
      correctIndex: 1,
    ),
    KnowledgeQuestion(
      id: 'K08',
      maskId: 'dalem',
      level: 'C2',
      question: 'Nilai utama yang digambarkan oleh Topeng Dalem Arsa Wijaya adalah…',
      options: [
        'Keberanian dan ketangkasan panglima perang',
        'Kepemimpinan ideal yang tenang, welas asih, dan adil',
        'Humor dan kritik sosial',
        'Kekuatan magis dan hukuman karma',
      ],
      correctIndex: 1,
    ),
    KnowledgeQuestion(
      id: 'K09',
      maskId: 'jauk',
      level: 'C1',
      question: 'Ciri khas penampilan Tari Jauk Keras adalah…',
      options: [
        'Menaburkan beras kuning dan uang kepeng',
        'Kuku panjang (canggal) dan gerak mata yang dinamis',
        'Lidah api yang menjulur hingga dada',
        'Wajah putih dengan senyum ramah',
      ],
      correctIndex: 1,
    ),
    KnowledgeQuestion(
      id: 'K10',
      maskId: 'penasar',
      level: 'C2',
      question: 'Peran Topeng Penasar dalam teater topeng Bali adalah…',
      options: [
        'Tokoh raja utama dalam cerita',
        'Penyampai cerita yang menerjemahkan sabda raja kepada penonton',
        'Tokoh jahat penentang raja',
        'Penari pembuka upacara sakral',
      ],
      correctIndex: 1,
    ),
    KnowledgeQuestion(
      id: 'K11',
      maskId: 'umum',
      level: 'C4',
      question: 'Topeng Barong Ket, Rangda, dan Sidhakarya sama-sama tergolong topeng…',
      options: [
        'Bebalihan (seni pertunjukan)',
        'Sakral (Wali)',
        'Punakawan',
        'Babad',
      ],
      correctIndex: 1,
    ),
    KnowledgeQuestion(
      id: 'K12',
      maskId: 'rangda',
      level: 'C4',
      question: 'Seorang wisatawan menganggap Rangda hanyalah simbol kejahatan yang harus dimusnahkan. Pemahaman yang lebih tepat menurut budaya Bali adalah…',
      options: [
        'Benar, karena Rangda selalu kalah oleh Barong',
        'Rangda dan Barong saling melengkapi; kebaikan dan keburukan selalu ada untuk menjaga keseimbangan',
        'Rangda hanyalah tokoh hiburan tanpa makna spiritual',
        'Rangda sebenarnya adalah pelindung desa yang utama',
      ],
      correctIndex: 1,
    ),
  ];
}
