"""Create reviewable offline translation drafts from the Korean catalog.

Requires ctranslate2, sentencepiece and opencc-python-reimplemented. The
model directory must contain a CTranslate2 M2M100 model and its tokenizer.
Existing reviewed entries are kept unless --replace is specified.
"""

import argparse
import collections
import json
import pathlib
import re

import ctranslate2
import sentencepiece
from opencc import OpenCC


ASSETS = pathlib.Path(__file__).resolve().parents[1] / 'lore2026_app/assets/common'
HANGUL = re.compile(r'[가-힣ㄱ-ㅣ]')
RACE = re.compile(r'(\{(?:orc|kobold|kob|troll|tro|draconian|dra):(?:글|말|script|speech):)((?:[^{}]|\{[^{}]*\})*)(\})')
CONTROL = r'\{[^{}]+\}|@[0-9A-Ga-g@]'
MARKER = re.compile(r'93\s*20\s*(\d\s*\d\s*\d)\s*79')


def read(path):
    return json.loads(path.read_text(encoding='utf-8'))


def write(path, data):
    temp = path.with_suffix('.tmp')
    temp.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    temp.replace(path)


class DraftTranslator:
    def __init__(self, model, target, terms, protected, device, beam):
        self.target = target
        self.terms = terms
        self.pattern = re.compile('|'.join([CONTROL, *map(re.escape, sorted(protected, key=len, reverse=True))]))
        self.tokenizer = sentencepiece.SentencePieceProcessor(model_file=str(model / 'sentencepiece.bpe.model'))
        self.beam = beam
        self.translator = ctranslate2.Translator(str(model), device=device, compute_type='int8_float16' if device == 'cuda' else 'int8', intra_threads=5, inter_threads=2 if device == 'cpu' else 1)
        self.cache = {}

    def infer(self, texts, beam=None):
        tokens = [['__ko__', *self.tokenizer.encode(t, out_type=str), '</s>'] for t in texts]
        results = self.translator.translate_batch(tokens, target_prefix=[[f'__{self.target}__']] * len(tokens), beam_size=beam or self.beam, max_batch_size=32, max_decoding_length=min(384, max(map(len, tokens)) * 3 + 20))
        return [self.tokenizer.decode(r.hypotheses[0][1:]) for r in results]

    def sentences(self, text):
        if len(text) <= 60 or text in self.terms:
            yield False, text
            return
        for part in re.split(r'(?<=[.!?])([ ]+)(?=[가-힣A-Za-z@{])', text):
            yield part.isspace(), part

    def parts(self, text):
        """Keep race delimiters, tabs and explicit line breaks out of translation."""
        if text in self.terms:
            yield False, text
            return
        for part in re.split(r'([\n\t])', text):
            offset = 0
            for match in RACE.finditer(part):
                yield from self.sentences(part[offset:match.start()])
                yield True, match[1]
                yield from self.sentences(match[2])
                yield True, match[3]
                offset = match.end()
            if part in ('\n', '\t'):
                yield True, part
            else:
                yield from self.sentences(part[offset:])

    def mask(self, text):
        tokens = []

        def replace(match):
            value = match[0]
            tokens.append(self.terms.get(value, value))
            return f'9320{len(tokens) - 1:03}79'

        return self.pattern.sub(replace, text), tokens

    def restore(self, result, tokens):
        seen = [int(re.sub(r'\s', '', m[1])) for m in MARKER.finditer(result)]
        if collections.Counter(seen) != collections.Counter(range(len(tokens))):
            return None
        restored = MARKER.sub(lambda m: tokens[int(re.sub(r'\s', '', m[1]))], result)
        if not restored.strip() or re.search(r'<unk>|⁇|\ufffd', restored) or HANGUL.search(re.sub(CONTROL, '', restored)):
            return None
        return restored

    def translate(self, values):
        chunks = list(dict.fromkeys(part for text in values for fixed, part in self.parts(text) if not fixed and HANGUL.search(part)))
        pending = [p for p in chunks if p not in self.cache and p not in self.terms]
        failed = []
        for offset in range(0, len(pending), 128):
            batch = pending[offset:offset + 128]
            masked = [self.mask(p) for p in batch]
            for part, (_, tokens), result in zip(batch, masked, self.infer([m[0] for m in masked])):
                restored = self.restore(result, tokens)
                if restored is None:
                    failed.append(part)
                else:
                    self.cache[part] = restored
            print(f'{self.target}: {min(offset + 128, len(pending))}/{len(pending)} ({len(failed)} retry)', flush=True)

        # Second pass uses beam search. If a protected marker disappears,
        # translate the surrounding phrases independently and retain the marker.
        for offset in range(0, len(failed), 64):
            batch = failed[offset:offset + 64]
            masked = [self.mask(p) for p in batch]
            for part, (_, tokens), result in zip(batch, masked, self.infer([m[0] for m in masked], beam=3)):
                restored = self.restore(result, tokens)
                if restored is not None:
                    self.cache[part] = restored
        failed = [p for p in failed if p not in self.cache]
        fragments = {}
        for part in failed:
            pieces = []
            offset = 0
            for match in self.pattern.finditer(part):
                pieces.append((False, part[offset:match.start()]))
                pieces.append((True, self.terms.get(match[0], match[0])))
                offset = match.end()
            pieces.append((False, part[offset:]))
            fragments[part] = pieces
        phrases = list(dict.fromkeys(p.strip() for pieces in fragments.values() for fixed, p in pieces if not fixed and HANGUL.search(p)))
        results = {}
        for offset in range(0, len(phrases), 64):
            batch = phrases[offset:offset + 64]
            results.update(zip(batch, self.infer(batch, beam=3)))
        for part, pieces in fragments.items():
            translated = []
            for fixed, p in pieces:
                if fixed or not HANGUL.search(p):
                    translated.append(p)
                else:
                    translated.append(results[p.strip()])
            separator = ' ' if self.target == 'en' else ''
            self.cache[part] = separator.join(x for x in translated if x).strip()
        print(f'{self.target}: {len(failed)} marker/translation fallback entries require editorial review', flush=True)
        return [''.join(part if fixed else self.terms.get(part, self.cache.get(part, part)) for fixed, part in self.parts(value)) for value in values]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('model', type=pathlib.Path)
    parser.add_argument('languages', nargs='+', choices=['en', 'ja', 'zh-Hans', 'zh-Hant'])
    parser.add_argument('--replace', action='store_true')
    parser.add_argument('--review-long', action='store_true', help='Regenerate longer source passages, keeping other existing entries')
    parser.add_argument('--device', choices=['cpu', 'cuda'], default='cpu')
    parser.add_argument('--beam', type=int, default=3)
    args = parser.parse_args()
    korean = read(ASSETS / 'language_ko.json')
    glossary = read(pathlib.Path(__file__).with_name('lore_translation_terms.json'))
    for language in args.languages:
        path = ASSETS / f'language_{language}.json'
        catalog = read(path) if path.exists() and not args.replace else {}
        missing = {key: value for key, value in korean.items() if key not in catalog or (args.review_long and len(value) > 60)}
        if language == 'zh-Hant':
            simplified = read(ASSETS / 'language_zh-Hans.json')
            convert = OpenCC('s2twp').convert
            catalog.update({key: convert(simplified[key]) for key in missing})
        else:
            terms = {key: value[language] for key, value in glossary.items() if language in value and key not in korean}
            protected = [key for key in terms if len(key) > 1 and len(glossary[key]) == 4 and key not in ('이름', '상태', '마력', '방어', '확인', '취소', '남성', '여성', '레벨', '좋음', '중독', '기절')]
            translator = DraftTranslator(args.model, 'zh' if language == 'zh-Hans' else language, terms, protected, args.device, args.beam)
            catalog.update(zip(missing, translator.translate(list(missing.values()))))
        for key, value in korean.items():
            if key in glossary and language in glossary[key]:
                catalog[key] = glossary[key][language]
            elif value in glossary and language in glossary[value]:
                catalog[key] = glossary[value][language]
        write(path, {key: catalog[key] for key in korean})
        print(f'{language}: {len(catalog)} messages written', flush=True)


if __name__ == '__main__':
    main()
