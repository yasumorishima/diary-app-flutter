"""日記の本文に付けるふりがなの辞書を、IPADIC から作る。

    python3 tool/furigana_dict/build.py <ipadic の CSV と *.def があるフォルダ> assets/furigana/ipadic.bin

IPADIC は Debian の mecab-ipadic パッケージに入っている（文字コードは EUC-JP）。
読む側は lib/services/reading_analyzer.dart。形式を変えたら両方を直す。

小さくするためにしていること
- 同じ表記・同じ品詞の語は、いちばん選ばれやすい 1 つだけ残す（ほかは選ばれない）
- 読みは漢字の部分だけ持つ
- 現代の日記にまず出ない文語の活用形と、組織名は入れない
- extra.txt の語を足す（新しい言葉と、IPADIC の読みが日記に合わない語）
- コストは 32 で割って丸める
"""
import glob
import os
import re
import struct
import sys

SCALE = 32
SKIP_FORMS = {'命令ｙｏ', '文語基本形', '体言接続特殊', '体言接続特殊２',
              '仮定縮約１', '未然ヌ接続', '現代基本形'}
SKIP_FILES = set(os.environ.get('SKIP', 'Noun.org.csv').split(','))

# extra.txt の種類 → IPADIC の品詞番号（left-id.def）
EXTRA_KINDS = {'名': 1285, 'する': 1283, '時': 1314, '形': 1287}
EXTRA_COST = 2500

KANJI = re.compile('[\u4e00-\u9fff\u3400-\u4dbf々]+')


def hira(s):
    return ''.join(chr(ord(c) - 0x60) if 'ァ' <= c <= 'ヶ' else c for c in s)


def kanji_readings(surface, reading):
    """漢字の部分ごとの読み。分けられないときは語全体で 1 つ（先頭に *）。"""
    surface, reading = hira(surface), hira(reading)
    pattern, last = '', 0
    for m in KANJI.finditer(surface):
        pattern += re.escape(surface[last:m.start()]) + '(.+?)'
        last = m.end()
    pattern += re.escape(surface[last:])
    m = re.fullmatch(pattern, reading)
    return '/'.join(m.groups()) if m else '*' + reading


def encode_reading(s):
    out = bytearray()
    for c in s:
        if c == '/':
            out.append(1)
        elif c == '*':
            out.append(2)
        elif c == 'ー':
            out.append(3)
        elif 'ぁ' <= c <= 'ゖ':
            out.append(ord(c) - 0x3041 + 4)
        else:
            return None
    return bytes(out)


def quantize(v):
    return max(-32768, min(32767, round(v / SCALE)))


def planes(values):
    """16 ビットの数を、上の桁と下の桁に分けて並べる（圧縮がよく効く）。"""
    raw = struct.pack('<%dH' % len(values), *[v & 0xffff for v in values])
    return raw[1::2] + raw[0::2]


def main(src, dst):
    read = lambda name: open(os.path.join(src, name), encoding='euc-jp').read()
    best = {}
    for path in sorted(glob.glob(os.path.join(src, '*.csv'))):
        if os.path.basename(path) in SKIP_FILES:
            continue
        for line in open(path, encoding='euc-jp'):
            f = line.rstrip('\n').split(',')
            if f[0].startswith('"') or len(f) < 12 or f[9] in SKIP_FORMS:
                continue
            surface, left, right, cost, reading = f[0], int(f[1]), int(f[2]), int(f[3]), f[11]
            assert left == right
            # 数字の入った語は外す（読みは reading_rules.dart が決める）
            if re.search('[０-９]..*|.[０-９]', surface) or any(ord(c) > 0xffff for c in surface):
                continue
            if surface == '日本':  # 国の名前は「にっぽん」で入っている
                reading = 'ニホン'
            code = b''
            if KANJI.search(surface):
                code = encode_reading(kanji_readings(surface, reading))
                if code is None:
                    continue
            key = (surface, left)
            if key not in best or cost < best[key][0]:
                best[key] = (cost, code)

    for line in open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'extra.txt'),
                     encoding='utf-8'):
        kind, *items = line.split() or ['#']
        if kind == '#':
            continue
        for item in items:
            surface, reading = item.split('=')
            best[surface, EXTRA_KINDS[kind]] = (
                EXTRA_COST, encode_reading(kanji_readings(surface, reading)))

    words = {}
    for (surface, pos), (cost, code) in best.items():
        words.setdefault(surface, []).append((pos, cost, code))
    surfaces = sorted(words)

    shared, rest, chars, counts = bytearray(), bytearray(), [], bytearray()
    pos_col, cost_col, reading_len, readings = [], [], bytearray(), bytearray()
    prev = ''
    for s in surfaces:
        n = len(os.path.commonprefix([prev, s]))
        shared.append(n)
        rest.append(len(s) - n)
        chars += [ord(c) for c in s[n:]]
        prev = s
        entries = sorted(words[s])
        counts.append(len(entries))
        for pos, cost, code in entries:
            pos_col.append(pos)
            cost_col.append(quantize(cost))
            reading_len.append(len(code))
            readings += code

    lines = read('matrix.def').split('\n')
    size = int(lines[0].split()[0])
    matrix = [0] * (size * size)
    for line in lines[1:]:
        if line:
            r, l, c = map(int, line.split())
            matrix[r * size + l] = quantize(c)
    # 同じ並びの行は 1 つにまとめる
    rows, row_of, unique = {}, [], []
    for r in range(size):
        row = tuple(matrix[r * size:(r + 1) * size])
        if row not in rows:
            rows[row] = len(unique)
            unique.append(row)
        row_of.append(rows[row])
    cells = [v for row in unique for v in row]

    categories = ['DEFAULT', 'SPACE', 'KANJI', 'SYMBOL', 'NUMERIC', 'ALPHA',
                  'HIRAGANA', 'KATAKANA', 'KANJINUMERIC', 'GREEK', 'CYRILLIC']
    unknown = []
    for line in read('unk.def').split('\n'):
        if line:
            f = line.split(',')
            unknown += [categories.index(f[0].strip()), int(f[1]), quantize(int(f[3]))]

    u16 = lambda v: struct.pack('<%dH' % len(v), *[x & 0xffff for x in v])
    sections = [
        bytes(shared), bytes(rest), planes(chars), bytes(counts),
        planes(pos_col), planes(cost_col), bytes(reading_len), bytes(readings),
        u16(row_of), planes(cells), u16(unknown),
    ]
    with open(dst, 'wb') as out:
        out.write(b'FRG1' + struct.pack('<II', size, len(sections)))
        for s in sections:
            out.write(struct.pack('<I', len(s)))
        for s in sections:
            out.write(s)
    import zlib
    print('words', len(surfaces), 'entries', len(pos_col), 'rows', len(unique))
    print('raw', os.path.getsize(dst), 'deflated',
          [len(zlib.compress(s, 9)) for s in sections],
          len(zlib.compress(open(dst, 'rb').read(), 9)))


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
