"""Bangun sesi demo (DATA DUMMY) lengkap dengan log event dari CSV dummy.

Masukan : laporan/data_dummy_penelitian.csv  (kolom = "Salin CSV Ringkasan")
Keluaran: assets/demo/sesi_dummy.json        (format = StudySession.toJson)

Log event disusun sedemikian rupa sehingga SessionMetrics di aplikasi
menghasilkan kembali angka yang sama persis dengan CSV (durasi AR, jumlah
pertanyaan, think time, latensi AI, TTS, putar ulang, dst.). Hal ini diuji
oleh test/demo_data_test.dart.

Skrip juga menormalkan CSV agar konsisten dengan logika aplikasi:
  - created_at memakai format ISO 8601 (jam dua digit), seperti ekspor aplikasi;
  - masks_viewed >= masks_explored (topeng harus dilihat sebelum ditanyai);
  - avg_question_words = jumlah kata / jumlah pertanyaan (rata-rata bilangan bulat).

Jalankan dari akar proyek:  python3 laporan/buat_sesi_demo.py
"""

import csv
import json
import random
import re
from datetime import datetime, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CSV_PATH = ROOT / 'laporan' / 'data_dummy_penelitian.csv'
OUT_PATH = ROOT / 'assets' / 'demo' / 'sesi_dummy.json'
INSTRUMENTS = ROOT / 'lib' / 'research' / 'research_instruments.dart'
MASKS_DART = ROOT / 'lib' / 'models' / 'balinese_mask.dart'

MAX_THINK_MS = 120_000  # SessionMetrics.maxThinkGapSec

CLARIFICATION_KEYWORDS = [
    'ulang', 'maksud', 'tidak paham', 'tidak mengerti', 'gak paham',
    'nggak paham', 'kurang jelas', 'tidak jelas', 'apa artinya',
    'jelaskan lagi', 'sekali lagi',
]

# ───────────────────────── Bank pertanyaan lisan ─────────────────────────
VOICE_QUESTIONS = {
    'barong': [
        'Barong itu hewan apa?',
        'Barong Ket melambangkan apa?',
        'Kenapa Barong disebut pelindung desa?',
        'Kapan biasanya Barong ditarikan di pura?',
        'Apa bedanya Barong Ket dengan Barong lain?',
        'Siapa saja penari yang ada di dalam Barong?',
        'Bagaimana hubungan Barong dengan Rangda dalam pertunjukan?',
        'Apa makna warna emas pada hiasan Barong?',
    ],
    'rangda': [
        'Rangda itu siapa?',
        'Kenapa wajah Rangda menyeramkan?',
        'Apa arti nama Rangda?',
        'Apakah Rangda selalu dianggap jahat?',
        'Rangda biasanya muncul dalam cerita apa?',
        'Kenapa rambut Rangda panjang dan putih?',
        'Bagaimana cara masyarakat memperlakukan topeng Rangda?',
        'Apa hubungan Rangda dengan kisah Calonarang?',
    ],
    'sidhakarya': [
        'Sidhakarya itu tokoh apa?',
        'Kapan Topeng Sidhakarya ditampilkan?',
        'Kenapa wajah Sidhakarya berwarna putih?',
        'Apa arti kata Sidhakarya?',
        'Siapa Brahmana Keling itu?',
        'Mengapa Sidhakarya muncul di akhir pertunjukan?',
        'Apa yang dibagikan Sidhakarya kepada penonton?',
        'Kenapa Sidhakarya masuk warisan budaya UNESCO?',
    ],
    'dalem': [
        'Topeng Dalem itu menggambarkan siapa?',
        'Siapa Dalem Arsa Wijaya?',
        'Kenapa warna Topeng Dalem halus?',
        'Bagaimana sifat raja dalam Topeng Dalem?',
        'Apakah Topeng Dalem boleh berbicara?',
        'Topeng Dalem termasuk topeng sakral atau bebalihan?',
        'Gerakan Topeng Dalem lambat atau cepat?',
        'Apa pesan moral dari Topeng Dalem?',
    ],
    'jauk': [
        'Jauk Keras itu karakter apa?',
        'Kenapa matanya melotot?',
        'Apa arti warna merah pada Jauk?',
        'Tari Jauk biasanya dibawakan kapan?',
        'Apakah penari Jauk berbicara?',
        'Bedanya Jauk Keras dan Jauk Manis apa?',
        'Kenapa sarung tangan Jauk berkuku panjang?',
        'Apa makna gerakan cepat dalam Tari Jauk?',
    ],
    'penasar': [
        'Penasar itu tokoh apa?',
        'Kenapa Penasar boleh berbicara?',
        'Apa bedanya Penasar dengan Wijil?',
        'Bahasa apa yang dipakai Penasar?',
        'Apakah Penasar itu tokoh lucu?',
        'Kenapa topeng Penasar setengah wajah?',
        'Apa tugas Penasar dalam pertunjukan topeng?',
        'Bagaimana Penasar menghubungkan cerita dengan penonton?',
    ],
}

# Pertanyaan lanjutan singkat yang berlaku untuk topeng mana pun.
SHORT_QUESTIONS = [
    'Terbuat dari apa?',
    'Asalnya dari mana?',
    'Dipakai kapan?',
    'Siapa pembuatnya?',
    'Ini sakral?',
]

CLARIFICATION_QUESTIONS = {
    'barong': [
        'Bisa diulang lagi?',
        'Maksudnya Rwa Bhineda itu apa?',
        'Saya kurang jelas soal Kayu Pule tadi',
        'Tolong jelaskan lagi soal musuh Barong',
    ],
    'rangda': [
        'Bisa diulang bagian Calonarang?',
        'Maksudnya Pasupati itu apa?',
        'Saya tidak paham soal Walu Nateng Dirah',
        'Tolong jelaskan lagi kenapa disucikan',
    ],
    'sidhakarya': [
        'Bisa diulang lagi?',
        'Maksudnya upacara belum sah itu bagaimana?',
        'Saya kurang jelas soal beras kuning',
        'Tolong jelaskan lagi kisah Gelgel',
    ],
    'dalem': [
        'Bisa diulang lagi?',
        'Maksudnya raja ideal itu seperti apa?',
        'Saya kurang jelas soal ekspresinya',
        'Tolong jelaskan lagi nilai kepemimpinannya',
    ],
    'jauk': [
        'Bisa diulang lagi?',
        'Maksudnya Canggal itu apa?',
        'Saya kurang jelas soal irama gamelannya',
        'Tolong jelaskan lagi ekspresi matanya',
    ],
    'penasar': [
        'Bisa diulang lagi?',
        'Maksudnya kritik sosial itu bagaimana?',
        'Saya kurang jelas bedanya dengan Wijil',
        'Tolong jelaskan lagi soal setengah wajah',
    ],
}

# Kata pembuka opsional pertanyaan lisan (untuk variasi panjang pertanyaan).
PREFIXES = ['', 'Oh ya,', 'Terus', 'Lalu', 'Kak,', 'Saya penasaran,',
            'Kalau boleh tahu,', 'Coba ceritakan, kalau', 'Hmm, saya ingin tahu,']


def words(text):
    return len(text.split())


QUESTION_WORDS = {'Apa', 'Apakah', 'Kenapa', 'Mengapa', 'Bagaimana', 'Kapan', 'Siapa',
                  'Bedanya', 'Gerakan', 'Bahasa', 'Tari', 'Bisa', 'Maksudnya', 'Saya', 'Tolong',
                  'Terbuat', 'Asalnya', 'Dipakai', 'Ini'}


def lower_first(text):
    first = text.split()[0].rstrip(',?')
    return text[0].lower() + text[1:] if first in QUESTION_WORDS else text


def is_clarification(text):
    t = text.lower()
    return any(k in t for k in CLARIFICATION_KEYWORDS)


def load_correct_indices():
    src = INSTRUMENTS.read_text(encoding='utf-8')
    pairs = re.findall(r"id: '(K\d+)'.*?options: \[(.*?)\],\s*correctIndex: (\d+)", src, re.S)
    return {qid: (int(ci), opts.count("'") // 2) for qid, opts, ci in pairs}


def load_chip_questions():
    src = MASKS_DART.read_text(encoding='utf-8')
    chips = {}
    for mid, block in re.findall(r"id: '(\w+)'.*?commonQuestions: \[(.*?)\]", src, re.S):
        chips[mid] = re.findall(r"'(.*?)'", block)
    return chips


MASK_IDS = ['barong', 'rangda', 'sidhakarya', 'dalem', 'jauk', 'penasar']


def iso(dt):
    return dt.strftime('%Y-%m-%dT%H:%M:%S.') + f'{dt.microsecond // 1000:03d}'


def parse_created(s):
    date, time = s.split('T')
    h, m, rest = time.split(':')
    return datetime.fromisoformat(f'{date}T{int(h):02d}:{m}:{rest}')


def split_sum(rng, total, n, lo, hi, spread=0.35):
    """Bagi `total` (ms) menjadi n bilangan bulat dalam [lo, hi] secara acak."""
    assert n >= 1 and lo * n <= total <= hi * n, (total, n, lo, hi)
    mean = total / n
    vals = [max(lo, min(hi, int(rng.gauss(mean, mean * spread)))) for _ in range(n)]
    diff = total - sum(vals)
    i = 0
    while diff != 0:
        k = i % n
        step = max(-(vals[k] - lo), min(hi - vals[k], diff if abs(diff) < 997 else (997 if diff > 0 else -997)))
        vals[k] += step
        diff -= step
        i += 1
    return vals


def pick_question_texts(rng, plan, target_words):
    """Pilih teks pertanyaan sehingga jumlah kata == target_words.

    Pertanyaan lisan dalam satu sesi tidak diulang (kecuali bank habis).
    """
    texts, bases, options = [], [], []
    for q in plan:
        if q['source'] == 'chip':
            texts.append(q['chip'])
            bases.append(None)
            options.append(None)
            continue
        if q['clar']:
            bank = CLARIFICATION_QUESTIONS[q['mask']]
        else:
            bank = VOICE_QUESTIONS[q['mask']] + SHORT_QUESTIONS
        cands = []
        for base in bank:
            for p in PREFIXES:
                t = base if not p else f"{p} {lower_first(base)}"
                if is_clarification(t) == q['clar']:
                    cands.append(((q['mask'], base), t))
        options.append(cands)
        taken = {b for b in bases if b}
        fresh = [c for c in cands if c[0] not in taken and c[1] == c[0][1]] or cands
        b, t = rng.choice(fresh)
        bases.append(b)
        texts.append(t)

    free = [i for i, o in enumerate(options) if o is not None]
    for _ in range(20000):
        diff = target_words - sum(words(t) for t in texts)
        if diff == 0 or not free:
            break
        i = rng.choice(free)
        cur = words(texts[i])
        taken = {b for k, b in enumerate(bases) if b and k != i}
        better = [c for c in options[i]
                  if c[0] not in taken and 0 < (words(c[1]) - cur) * (1 if diff > 0 else -1) <= abs(diff)]
        if better:
            bases[i], texts[i] = rng.choice(better)
    return texts


def build_session(row, rng, chips, correct):
    cond = row['condition']
    voice_cond = cond == 'suara'
    tq = int(row['total_questions'])
    vq = int(row['voice_questions'])
    cq = int(row['chip_questions'])
    me = int(row['masks_explored'])
    mv = max(int(row['masks_viewed']), me)
    fl = int(row['failed_listens'])
    clar = int(row['clarification_requests'])
    hist = int(row['history_opens'])
    df = int(row['delivery_failures'])
    t_int = int(row['tts_interrupted'] or 0)
    replays = int(row['audio_replays'] or 0)
    dur_ms = round(float(row['ar_duration_sec']) * 1000)
    lat_total = round(float(row['avg_ai_latency_sec']) * 1000 * tq)
    target_words = round(float(row['avg_question_words']) * tq)

    # ── Topeng: urutan dilihat & pembagian pertanyaan ──
    masks = MASK_IDS[:]
    rng.shuffle(masks)
    asked = masks[:me]
    unasked = masks[me:mv]
    counts = [1] * me
    for _ in range(tq - me):
        counts[rng.randrange(me)] += 1

    plan = []
    for mi, m in enumerate(asked):
        for k in range(counts[mi]):
            plan.append({'mask': m, 'first_on_mask': k == 0, 'source': 'voice', 'clar': False,
                         'error': False, 'interrupt': False, 'replays': 0, 'failed': 0})

    # Sumber pertanyaan: maksimal 3 chip per topeng (jumlah chip di aplikasi).
    chip_slots = list(range(tq))
    rng.shuffle(chip_slots)
    per_mask = {m: 0 for m in asked}
    n_chip = 0
    for i in chip_slots:
        if n_chip == cq:
            break
        m = plan[i]['mask']
        if per_mask[m] < 3:
            plan[i]['source'] = 'chip'
            per_mask[m] += 1
            n_chip += 1
    assert n_chip == cq
    for m in asked:
        pool = chips[m][:]
        rng.shuffle(pool)
        for q in plan:
            if q['mask'] == m and q['source'] == 'chip':
                q['chip'] = pool.pop()

    voice_idx = [i for i, q in enumerate(plan) if q['source'] == 'voice']
    clar_pref = [i for i in voice_idx if not plan[i]['first_on_mask']]
    clar_other = [i for i in voice_idx if plan[i]['first_on_mask'] and i > 0]
    rng.shuffle(clar_pref)
    rng.shuffle(clar_other)
    clar_idx = (clar_pref + clar_other)[:clar]
    assert len(clar_idx) == clar
    for i in clar_idx:
        plan[i]['clar'] = True

    for i in rng.sample(range(tq), df):
        plan[i]['error'] = True

    # Input suara gagal terjadi sebelum pertanyaan lisan.
    for _ in range(fl):
        plan[rng.choice(voice_idx)]['failed'] += 1

    # ── Celah panjang (> 120 dtk, eksplorasi model 3D) di pergantian topeng ──
    switch_points = [i for i, q in enumerate(plan) if q['first_on_mask'] and i > 0]

    # TTS terinterupsi: pertanyaan berikutnya pada topeng yang sama.
    if voice_cond:
        ok_answers = [i for i, q in enumerate(plan) if not q['error']]
        assert len(ok_answers) == int(row['tts_played'])
        cand = [i for i in ok_answers if i + 1 < tq and not plan[i + 1]['first_on_mask']]
        rng.shuffle(cand)
        assert len(cand) >= t_int, row['participant_id']
        for i in cand[:t_int]:
            plan[i]['interrupt'] = True
        rep_cand = [i for i in ok_answers if not plan[i]['interrupt']]
        for _ in range(replays):
            plan[rng.choice(rep_cand)]['replays'] += 1

    texts = pick_question_texts(rng, plan, target_words)
    for q, t in zip(plan, texts):
        q['text'] = t
        assert is_clarification(t) == q['clar'], t

    # ── Durasi tetap ──
    lats = split_sum(rng, lat_total, tq, 900, 9000, 0.25)
    for q, l in zip(plan, lats):
        q['lat'] = l
        if q['source'] == 'voice':
            q['speak'] = rng.randint(2200, 5200)
            q['fails'] = [(rng.randint(3000, 6000), rng.randint(900, 2500)) for _ in range(q['failed'])]
        ans_words = rng.randint(34, 58)
        q['ans_words'] = ans_words
        q['ans_chars'] = int(ans_words * rng.uniform(6.1, 6.9))
        if voice_cond and not q['error']:
            full = int(ans_words / 2.45 * 1000) + rng.randint(-600, 600)
            q['tts_delay'] = rng.randint(40, 140)
            q['tts'] = int(full * rng.uniform(0.3, 0.7)) if q['interrupt'] else full
            q['rep'] = [(rng.randint(800, 2600), full + rng.randint(-300, 300)) for _ in range(q['replays'])]

    def answer_block(q):
        """Durasi dari aksi pertama (listen_start/chip) sampai umpan balik selesai."""
        d = 0
        if q['source'] == 'voice':
            d += sum(a + b for a, b in q['fails']) + q['speak'] + rng.randint(120, 380)
            q['to_question'] = d
        else:
            q['to_question'] = 0
        d += q['lat']
        if voice_cond and not q['error']:
            d += q['tts_delay'] + q['tts'] + sum(a + 40 + b for a, b in q['rep'])
        return d

    fixed = 3000 + sum(answer_block(q) for q in plan)

    # Celah pendek (dihitung sebagai think time) & celah setelah TTS terinterupsi.
    n_gaps = tq - 1
    leftover0 = dur_ms - fixed
    max_long = min(len(switch_points), n_gaps - 1)
    think_mean = float(row['avg_think_time_sec']) * 1000

    def plan_gaps(n_long):
        long_set = set(rng.sample(switch_points, n_long))
        counted = [i for i in range(1, tq) if i not in long_set]
        interrupted_after = [i for i in counted if plan[i - 1]['interrupt']]
        target = round(think_mean * len(counted))
        short = {i: rng.randint(400, 1500) for i in interrupted_after}
        others = [i for i in counted if i not in short]
        rest = target - sum(short.values())
        vals = split_sum(rng, rest, len(others), 1500, MAX_THINK_MS - 1000)
        short.update(zip(others, vals))
        return long_set, short

    n_long = max_long
    while n_long > 0 and leftover0 - think_mean * (tq - 1 - n_long) < n_long * 130_000 + 40_000:
        n_long -= 1
    long_set, gaps = plan_gaps(n_long)
    leftover = dur_ms - fixed - sum(gaps.values())
    assert leftover >= n_long * 125_000 + 20_000, (row['participant_id'], leftover)

    # Sisa waktu: eksplorasi awal, celah panjang, dan waktu akhir sesi.
    spare = leftover - n_long * 125_000 - 20_000
    parts = [rng.random() + 0.2 for _ in range(n_long + 2)]
    shares = [int(spare * p / sum(parts)) for p in parts]
    shares[-1] += spare - sum(shares)
    initial = 10_000 + shares[0]
    for k, i in enumerate(sorted(long_set)):
        gaps[i] = 125_000 + shares[1 + k]
    tail = 10_000 + shares[-1]

    # ── Susun event ──
    created = parse_created(row['created_at'])
    ar_start = created + timedelta(minutes=rng.randint(11, 16), seconds=rng.randint(0, 59))
    events = []

    def ev(ms, typ, data=None):
        events.append((ms, len(events), typ, data or {}))

    ev(0, 'ar_start')
    ev(3000, 'mask_view', {'mask': asked[0]})
    t = 3000 + initial
    hist_slots = rng.sample(range(1, tq + 1), min(hist, tq)) + [tq] * max(0, hist - tq)
    pending_unasked = unasked[:]
    rng.shuffle(pending_unasked)
    long_sorted = sorted(long_set)
    unasked_at = {}
    for m in pending_unasked:
        key = rng.choice(long_sorted) if long_sorted else 'tail'
        unasked_at.setdefault(key, []).append(m)

    for i, q in enumerate(plan):
        if i > 0:
            g = gaps[i]
            gap_start = t
            marks = []
            for m in unasked_at.get(i, []):
                marks.append(('mask_view', {'mask': m}))
            if q['first_on_mask']:
                marks.append(('mask_view', {'mask': q['mask']}))
            for _ in range(hist_slots.count(i)):
                marks.insert(0, ('history_open', {'mask': plan[i - 1]['mask']}))
            for k, (typ, data) in enumerate(marks):
                ev(gap_start + int(g * (k + 1) / (len(marks) + 1)), typ, data)
            t = gap_start + g
        m = q['mask']
        if q['source'] == 'voice':
            for a, b in q['fails']:
                ev(t, 'listen_start', {'mask': m})
                ev(t + a, 'listen_end', {'mask': m, 'durationMs': a, 'empty': True})
                t += a + b
            ev(t, 'listen_start', {'mask': m})
            ev(t + q['speak'], 'listen_end', {'mask': m, 'durationMs': q['speak'], 'empty': False})
            t += q['speak']
            t = t + (q['to_question'] - sum(a + b for a, b in q['fails']) - q['speak'])
        ev(t, 'question', {'mask': m, 'source': q['source'], 'text': q['text'], 'words': words(q['text'])})
        t += q['lat']
        err = q['error']
        ev(t, 'ai_response', {
            'mask': m, 'latencyMs': q['lat'],
            'chars': 0 if err else q['ans_chars'], 'words': 0 if err else q['ans_words'],
            'error': err, 'voice': voice_cond and not err, 'text': (not voice_cond) and not err,
        })
        if voice_cond and not err:
            t += q['tts_delay']
            ev(t, 'tts_start', {'mask': m, 'replay': False})
            t += q['tts']
            ev(t, 'tts_end', {'mask': m, 'replay': False, 'durationMs': q['tts'], 'completed': not q['interrupt']})
            for a, b in q['rep']:
                t += a
                ev(t, 'tts_replay', {'mask': m, 'wasSpeaking': False})
                t += 40
                ev(t, 'tts_start', {'mask': m, 'replay': True})
                t += b
                ev(t, 'tts_end', {'mask': m, 'replay': True, 'durationMs': b, 'completed': True})

    tail_marks = [('mask_view', {'mask': m}) for m in unasked_at.get('tail', [])]
    tail_marks += [('history_open', {'mask': plan[-1]['mask']})] * hist_slots.count(tq)
    for k, (typ, data) in enumerate(tail_marks):
        ev(t + int(tail * (k + 1) / (len(tail_marks) + 1)), typ, data)
    t += tail
    assert t == dur_ms, (row['participant_id'], t, dur_ms)
    ev(t, 'ar_end')

    events.sort(key=lambda e: (e[0], e[1]))
    ar_end = ar_start + timedelta(milliseconds=dur_ms)

    def answers(prefix):
        out = {}
        for qid, (ci, n_opt) in correct.items():
            v = row[f'{prefix}_{qid}']
            if v == '':
                continue
            out[qid] = ci if v == '1' else rng.choice([o for o in range(n_opt) if o != ci])
        return out

    session = {
        'id': row['session_id'],
        'participantId': row['participant_id'],
        'condition': cond,
        'allocation': row['allocation'],
        'age': int(row['age']),
        'gender': row['gender'],
        'arExperience': row['ar_experience'],
        'chatbotExperience': row['chatbot_experience'],
        'priorFamiliarity': int(row['prior_familiarity']),
        'createdAt': iso(created),
        'arStartedAt': iso(ar_start),
        'arEndedAt': iso(ar_end),
        'completedAt': iso(ar_end + timedelta(minutes=rng.randint(12, 18), seconds=rng.randint(0, 59))),
        'preTest': answers('pre'),
        'postTest': answers('post'),
        'paas': int(row['paas']),
        'ues': {k[4:]: int(v) for k, v in row.items() if k.startswith('ues_') and k[4:6] in ('FA', 'PU', 'AE', 'RW') and v},
        'manipulationCheck': {k[3:]: int(v) for k, v in row.items() if k.startswith('mc_') and v},
        'comment': row['comment'],
        'events': [
            {'t': iso(ar_start + timedelta(milliseconds=ms)), 'type': typ, 'data': data}
            for ms, _, typ, data in events
        ],
    }
    actual_words = sum(words(q['text']) for q in plan)
    return session, mv, actual_words


def main():
    with CSV_PATH.open(newline='', encoding='utf-8') as f:
        reader = csv.DictReader(f)
        header = reader.fieldnames
        rows = list(reader)

    chips = load_chip_questions()
    correct = load_correct_indices()
    rng = random.Random(2026)
    sessions = []
    for row in rows:
        session, mv, n_words = build_session(row, rng, chips, correct)
        sessions.append(session)
        row['created_at'] = session['createdAt']
        row['masks_viewed'] = str(mv)
        row['avg_question_words'] = f"{n_words / int(row['total_questions']):.3f}"

    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    OUT_PATH.write_text(json.dumps(sessions, ensure_ascii=False, separators=(',', ':')), encoding='utf-8')

    with CSV_PATH.open('w', newline='', encoding='utf-8') as f:
        w = csv.DictWriter(f, fieldnames=header, lineterminator='\r\n')
        w.writeheader()
        w.writerows(rows)

    n_events = sum(len(s['events']) for s in sessions)
    print(f'{len(sessions)} sesi, {n_events} event -> {OUT_PATH.relative_to(ROOT)}')


if __name__ == '__main__':
    main()
