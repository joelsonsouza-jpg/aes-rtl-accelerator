#!/usr/bin/env python3
"""Referência independente AES-128 para a Semana 6 (Python 3, sem dependências)."""

KEY = bytes.fromhex('000102030405060708090a0b0c0d0e0f')
IV = int('0f0e0d0c0b0a09080706050403020100', 16)
COUNTER = 3
BASE = (0x00112233, 0x44556677, 0x8899AABB, 0xCCDDEEFF)
MASK128 = (1 << 128) - 1


def mul(a, b):
    r = 0
    for _ in range(8):
        if b & 1:
            r ^= a
        a = (a << 1) ^ (0x11B if a & 0x80 else 0)
        b >>= 1
    return r & 0xFF


def gf_pow(a, n):
    r = 1
    while n:
        if n & 1:
            r = mul(r, a)
        a = mul(a, a)
        n >>= 1
    return r


def rotl8(x, n):
    return ((x << n) | (x >> (8 - n))) & 0xFF


def sb(x):
    v = gf_pow(x, 254) if x else 0
    return v ^ rotl8(v, 1) ^ rotl8(v, 2) ^ rotl8(v, 3) ^ rotl8(v, 4) ^ 0x63


SBOX = tuple(sb(i) for i in range(256))


def expand(key):
    words = [list(key[i:i+4]) for i in range(0, 16, 4)]
    rc = 1
    for i in range(4, 44):
        t = list(words[-1])
        if i % 4 == 0:
            t = [SBOX[x] for x in (t[1:] + t[:1])]
            t[0] ^= rc
            rc = mul(rc, 2)
        words.append([words[i-4][j] ^ t[j] for j in range(4)])
    return [sum((words[4*r+j] for j in range(4)), []) for r in range(11)]


ROUND_KEYS = expand(KEY)


def encrypt(block):
    s = list(block)
    s = [x ^ k for x, k in zip(s, ROUND_KEYS[0])]
    for rnd in range(1, 11):
        s = [SBOX[x] for x in s]
        s = [s[4*((c+r) % 4) + r] for c in range(4) for r in range(4)]
        if rnd != 10:
            mixed = []
            for c in range(4):
                a, b, c_, d = s[4*c:4*c+4]
                mixed.extend((
                    mul(a, 2) ^ mul(b, 3) ^ c_ ^ d,
                    a ^ mul(b, 2) ^ mul(c_, 3) ^ d,
                    a ^ b ^ mul(c_, 2) ^ mul(d, 3),
                    mul(a, 3) ^ b ^ c_ ^ mul(d, 2),
                ))
            s = mixed
        s = [x ^ k for x, k in zip(s, ROUND_KEYS[rnd])]
    return bytes(s)


def make_plaintext(block_index):
    words = [(w ^ ((block_index * 0x01010101) & 0xFFFFFFFF)) for w in BASE]
    return b''.join(w.to_bytes(4, 'big') for w in words)


def encrypt_mode(mode, n):
    chaining = IV
    result = bytearray()
    for j in range(n):
        plain = int.from_bytes(make_plaintext(j), 'big')
        if mode == 0:  # ECB
            coded = int.from_bytes(encrypt(plain.to_bytes(16, 'big')), 'big')
        elif mode == 1:  # CBC
            coded = int.from_bytes(encrypt((plain ^ chaining).to_bytes(16, 'big')), 'big')
            chaining = coded
        elif mode == 5:  # CTR: AES(IV XOR zero_extend(counter + j))
            stream = int.from_bytes(encrypt((IV ^ (COUNTER + j)).to_bytes(16, 'big')), 'big')
            coded = plain ^ stream
        else:
            raise ValueError(mode)
        result.extend((coded & MASK128).to_bytes(16, 'big'))
    return result


def fnv_words(data):
    digest = 0x811C9DC5
    for i in range(0, len(data), 4):
        word = int.from_bytes(data[i:i+4], 'big')
        digest = ((digest ^ word) * 0x01000193) & 0xFFFFFFFF
    return digest


def main():
    known = encrypt(bytes.fromhex('00112233445566778899aabbccddeeff'))
    assert known.hex() == '69c4e0d86a7b0430d8cdb78070b4c55a', 'Falha no vetor FIPS-197 C.1'
    print('PASS: AES-128 Python - FIPS-197 C.1')
    from pathlib import Path
    all_words = []
    for mode, name in ((0, 'ECB'), (1, 'CBC'), (5, 'CTR')):
        for n in (1, 2, 256):
            digest = fnv_words(encrypt_mode(mode, n))
            print(f'{name:3} blocos={n:3} FNV32={digest:08X}')
        # Os casos de 1 e 2 blocos sao prefixos dos 256 blocos.
        result = encrypt_mode(mode, 256)
        all_words.extend(result[i:i+4].hex().upper()
                         for i in range(0, len(result), 4))
    out = Path(__file__).with_name('aes_w06_golden.hex')
    out.write_text('\n'.join(all_words) + '\n', encoding='ascii')
    print(f'PASS: {len(all_words)} palavras de referencia geradas em {out}')


if __name__ == '__main__':
    main()
