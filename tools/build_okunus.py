#!/usr/bin/env python3
"""Kur'an'ın Latin harfli Türkçe okunuşunu Uthmani Arapça metinden (web/data/quran/ar.json) kurallarla üretir.
Dışarıdan alınmış bir transliterasyon kullanılmaz. Ayet sonları vakıf (durma) hâliyle yazılır; vasıl elifi ve
harf-i tarif önceki kelimeye kesme işaretiyle bağlanır (ve'l-feth, mine's-semâi). Okuma için Arapça esastır."""
import json, os, re
P = os.path.join(os.path.dirname(__file__), '..', 'web', 'data', 'quran')
C = {'ب':'b','ت':'t','ث':'s','ج':'c','ح':'h','خ':'h','د':'d','ذ':'z','ر':'r','ز':'z','س':'s','ش':'ş','ص':'s','ض':'d','ط':'t','ظ':'z',
     'ع':"'",'غ':'ğ','ف':'f','ق':'k','ك':'k','ل':'l','م':'m','ن':'n','ه':'h','و':'v','ي':'y','ى':'y','ة':'t','ء':"'",'أ':"'",'إ':"'",'ؤ':"'",'ئ':"'"}
FA, DA, KA, SH, SU, SILENT, MAD, DAG = '\u064e','\u064f','\u0650','\u0651','\u06e1','\u0652','\u0653','\u0670'
TAN = {'\u064b':'a','\u0657':'a','\u064c':'u','\u065e':'u','\u064d':'i','\u0656':'i'}
IQ = '\u06e2\u06ed'
MARKS = set('\u064b\u064c\u064d\u064e\u064f\u0650\u0651\u0652\u0653\u0654\u0655\u0656\u0657\u065c\u065e\u0670\u06dc\u06e0\u06e1\u06e2\u06e4\u06e5\u06e6\u06e7\u06e8\u06ec\u06ed')
DROP = re.compile('[\u06d6\u06d7\u06d8\u06da\u06db\u06de\u06e9\u06e4\u2009]')
HV = set('صضطظقخغ')
NAMES = {'ا':'Elif','ل':'Lâm','م':'Mîm','ص':'Sâd','ر':'Râ','ك':'Kâf','ه':'Hâ','ي':'Yâ','ع':'Ayn','ط':'Tâ','س':'Sîn','ح':'Hâ','ق':'Kâf','ن':'Nûn'}
I_WASL = ('ٱمۡشُ','ٱبۡنُ','ٱقۡضُ','ٱئۡتُ','ٱمۡضُ','ٱسۡمُ','ٱمۡرُؤ')
HAMZA = set('ءأإؤئ')

def units(w):
    u = []
    for ch in w:
        if ch in MARKS and u: u[-1][1] += ch
        else: u.append([ch, ''])
    out = []
    for l, m in u:
        if l == 'ـ':
            if '\u0654' in m: l = 'ء'
            elif '\u06e7' in m: l = 'ۧ'; 
            elif '\u06e8' in m: l = 'ن'; m = SU
            elif DAG in m and out: out[-1][1] += DAG; continue
            else: continue
        elif '\u0655' in m or ('\u0654' in m and l in 'يىوا'): l = 'ء'
        out.append([l, m])
    return out

def vowel(k, l, nxt, nm, nn=''):
    """k: a/i/u; l: harf; nxt: sonraki harf, nm: işaretleri. Türkçe kalın/ince ünlü seçimi."""
    coda = nxt and (SU in nm or SH in nm)
    if k == 'a' and l not in HV and nxt == 'ر' and SU in nm and nn and nn in 'ضصط': return 'a'   # arz, ardı
    if k == 'a': return 'a' if l in HV or l in 'حعر' or (coda and (nxt in HV or nxt in 'حع')) else 'e'
    if k == 'i': return 'ı' if l in 'صضطظق' else 'i'
    return 'u' if l in HV or l in 'حعر' or (nxt and (nxt in HV or nxt in 'حع')) else 'ü'

def allah(us, i):
    """us[i:] Allah lafzı mı (ل + لَّ + ه)?"""
    if len(us) < i + 3 or [x[0] for x in us[i:i+3]] != ['ل','ل','ه'] or SH not in us[i+1][1] or FA not in us[i+1][1]: return False
    rest = us[i+3:]
    return not rest or (rest[0][0] == 'م' and SH in rest[0][1])

def word(w, last):
    """Kelimeyi (okunuş, vasılla mı başlar, tür) olarak döndürür."""
    us = units(w); out = []; i = 0; wasl = None; n = len(us)
    def add(s): out.append(s)
    while i < n:
        l, m = us[i]; nx = us[i+1] if i + 1 < n else ['', '']
        if l == 'ٱ':
            kind = 'allah' if allah(us, i+1) else None
            art = ''
            if kind: i += 2; piece = ('allah', 'll')
            elif nx[0] == 'ل' and SU in nx[1]: i += 2; art = 'l-'
            elif nx[0] == 'ل' and not nx[1] and i + 2 < n and SH in us[i+2][1]: i += 2; art = C[us[i][0]] + '-'; us[i][1] = us[i][1].replace(SH, '')
            elif nx[0] == 'ل' and not any(x in nx[1] for x in (SH,)) and nx[1] and i + 2 < n: i += 2; art = 'l' ; us_l = nx[1]; i -= 1
            else: i += 1
            if kind:
                l2 = us[i]  # şeddeli lâm
                if out: 
                    if out[-1].endswith('e'): out[-1] = out[-1][:-1] + 'a'
                    add('llâ')
                else: wasl = 'allah'; add('llâ')
                i += 1; continue
            if art == 'l': art = ''   # ٱلِ/ٱلَ: harf-i tarif + vasıl hemzesi (ör. ٱلِٱسۡمُ) -> normal işlenir
            if not art:
                # fiil/isim vasıl elifi: başta okunursa ünlüsü
                nxt2 = us[i+1] if i + 1 < n else ['', '']
                v0 = 'e' if us[i][0] == 'ل' else 'i'
                if v0 == 'i' and not w.lstrip('۞').startswith(I_WASL):
                    third = us[i+1][1] if SH not in us[i][1] and i + 1 < n else us[i][1]
                    if DA in third: v0 = 'u' if us[i][0] in HV or us[i][0] in 'حعر' else 'ü'
            if out:
                # kelime içi: önceki uzun ünlü kısalır
                add("'" + art)
            else: wasl = 'el' if art else v0; add(art)
            continue
        if l in ('ا',):
            i += 1
            if SILENT in m or '\u06e0' in m: continue
            continue   # uzatma, önceki harfte işlendi
        if l == 'ۧ':
            if out and out[-1][-1:] in 'iı': out[-1] = out[-1][:-1] + 'î'
            i += 1
            if KA in m: add('yi')
            elif FA in m: add('ye')
            continue
        if SILENT in m: i += 1; continue
        if l in 'ويى' and not any(x in m for x in (FA, DA, KA, SH, SU, *TAN)):
            # uzatma harfi (önceki harfte işlendi) ya da sessiz
            i += 1; continue
        # لِلۡ / لِلنّ : ön ek + harf-i tarif
        if l == 'ل' and i > 0 and us[i-1][0] == 'ل' and KA in us[i-1][1] and (i == 1 or (i == 2 and us[0][0] in 'وف') or (i == 2 and us[0][0] in 'أء')):
            if SU in m: add("'l-"); i += 1; continue
            if not m and SH in nx[1]:
                nx[1] = nx[1].replace(SH, ''); add("'" + C[nx[0]] + '-'); i += 1; continue
        c = C[l]
        if l == 'ل' and i > 0 and us[i-1][0] == 'ل' and allah(us, i-1): add('llâ'); i += 1; continue
        dbl = SH in m and i > 0 and (us[i-1][1] or us[i-1][0] not in C)   # başta ve idgamda tek yazılır
        cons = c * 2 if dbl and c != "'" else ('’' if dbl else c)
        tan = next((TAN[x] for x in m if x in TAN), None)
        k = 'a' if FA in m else 'u' if DA in m else 'i' if KA in m else None
        if k and any(x in m for x in IQ): tan, k = k, None
        if '\u065c' in m: add(cons + 'ê'); i += 1; continue
        if l in HAMZA and MAD in m and not k and not tan: add(cons + 'â'); i += 1; continue
        islast = last and all(x[0] in 'اىۧ' or SILENT in x[1] or (x[0] in 'وي' and not x[1].strip(MAD)) for x in us[i+1:])
        if tan:
            if islast:
                if l == 'ة': add('h')
                elif tan == 'a': add(cons + 'â')
                else: add(cons)
            else: add(cons + vowel(tan, l, None, '') + 'n')
            i += 1; continue
        if k:
            long = False; j = i + 1
            if k == 'a': long = DAG in m or (nx[0] == 'ا' and not any(x in nx[1] for x in (SILENT, '\u06e0'))) or (nx[0] in 'ىويا' and nx[0] and DAG in nx[1] and not any(x in nx[1] for x in (FA, DA, KA, SH, SU)))
            if k == 'u': long = '\u06e5' in m or (nx[0] == 'و' and not nx[1].strip(MAD+DAG) )
            if k == 'i': long = '\u06e6' in m or (nx[0] in 'يى' and nx[0] and not nx[1].strip(MAD)) or nx[0] == 'ۧ'
            if k == 'a' and nx[0] == 'ى' and not nx[1]: long = True
            if l == 'ة' and islast: add('h'); i += 1; continue
            if islast and i == n - 1 and not (long and not ('\u06e5' in m or '\u06e6' in m)):
                add(cons); i += 1; continue
            if long:
                v = {'a':'â','i':'î','u':'û'}[k]
                if k == 'i' and nx[0] == 'ۧ': i += 1; add(cons + 'î'); 
                else: add(cons + v); i += 1
                if k == 'i' and i < n and us[i][0] == 'ۧ' : 
                    mm = us[i][1]; i += 1
                    if FA in mm: add('ye')
                continue
            nn = us[i+2] if i + 2 < n else ['', '']
            nm = nx[1] + (SU if last and i + 2 == n and nx[0] in HV else '')   # durakta kapanan hece: halak
            add(cons + vowel(k, l, nx[0], nm, nn[0])); i += 1; continue
        if DAG in m: add(cons + 'â'); i += 1; continue
        add(cons); i += 1
    return out, wasl

BARE = re.compile('[\u064b-\u0650\u0656\u0657\u065e\u06e2\u06ed\u06e5\u06e6]$')
def stem(w):
    w = re.sub('^(.[^ء-ي]*)', lambda m: m[1].replace(SH, ''), w)
    while w and w[-1] in 'اى' or BARE.search(w) or w.endswith(SILENT): w = w[:-1]
    return w
VOCAB = set()
def prefixes(w):
    """Ve / fe / yâ öneklerini, kalan kısım Kur'an'da tek başına da geçiyorsa (ya da hemzeyle başlıyorsa) ayırır."""
    m = re.match('^(يَـ?ٰٓ?)(?=[ء-ي])(.{3,})$', w)
    if m: return [m[1], *prefixes(m[2])]
    if w[:2] in ('وَ', 'فَ') and len(w) > 3 and w[2] != 'ٱ' and ((w[2] in HAMZA and w[3] != SU) or stem(w[2:]) in VOCAB or re.match('^(لَا|مَا|لَٰك)', w[2:])): return [w[:2], *prefixes(w[2:])]
    return [w]
def ayah(text, muq):
    ws = [y for x in DROP.sub('', text).split() if x for y in prefixes(x)]
    res = []
    for idx, w in enumerate(ws):
        if muq and not any(x in w for x in (FA, DA, KA, *TAN)):
            res.append(' '.join(NAMES[u[0]].lower() for u in units(w))); continue
        parts, wasl = word(w, idx == len(ws) - 1)
        # hemze ve ayn: kelime başında ve iki ünlü arasında yazılmaz
        s = ''
        for p in parts:
            for a, ch in enumerate(p):
                if ch == "'" and len(p) > 1 and a == 0 and p[1] in 'aeıiuüâîûê' and (s == '' or s[-1] in 'aeıiuüâîûê-'): continue
                s += ch
        s = s.replace('’', "'"); s = re.sub("''+", "'", s)
        if re.match('^[بلك][' + FA + KA + '][' + ''.join(HAMZA) + ']', w) and re.match('^[blk][aeiı][aeıiuüâîû]', s): s = s[:2] + '-' + s[2:]
        s = s.replace('kurayş', 'kureyş')
        # kelime içi bağlaçlı vasıl: uzun ünlü kısalır (nadir)
        if wasl:
            if res and idx:
                prev = res[-1]
                if prev[-1:] in 'âîû':
                    heavy = units(ws[idx-1])
                    lt = [u for u in heavy if FA in u[1]]
                    a = 'a' if lt and (lt[-1][0] in HV or lt[-1][0] in 'حعر') else 'e'
                    dm = [u for u in heavy if DA in u[1]]; b = 'u' if dm and (dm[-1][0] in HV or dm[-1][0] in 'حعر') else 'ü'
                    prev = prev[:-1] + {'â':a,'î':'i','û':b}[prev[-1]]
                elif any(x in ws[idx-1] for x in TAN) or prev[-1:] not in 'aeıiuü': prev += 'i'
                if wasl == 'allah': prev = prev[:-1] + 'a' if prev[-1] == 'e' else prev; res[-1] = prev + s
                else: res[-1] = prev + "'" + s
                continue
            s = ('a' if wasl == 'allah' else 'e' if wasl == 'el' else wasl) + s
        res.append(s)
    out = re.sub("''+", "'", ' '.join(res))
    out = re.sub(r"([bcdfğhklmnprsştvyz])\1(?=-)", r'\1', out)
    out = re.sub(r"(?<![iı])iy$", 'î', out); out = re.sub(r"üv$", 'û', out)
    k = next(i for i, ch in enumerate(out) if ch.isalpha())
    up = {'i':'İ','ı':'I'}.get(out[k], out[k].upper())
    return out[:k] + up + out[k+1:]

def build():
    q = json.load(open(f'{P}/ar.json', encoding='utf-8'))
    VOCAB.update(stem(w) for a in q for t in a for w in DROP.sub('', t).split() if len(stem(w)) > 2)
    return [[ayah(a, j == 0 or (i == 41 and j == 1)) for j, a in enumerate(s)] for i, s in enumerate(q)]
if __name__ == '__main__':
    o = build(); json.dump(o, open(f'{P}/translit.json', 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':')); print('okunuş', sum(map(len, o)))
