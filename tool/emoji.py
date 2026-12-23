"""Makes the two emoji fonts and the list of every emoji to react with.

- assets/fonts/Emoji.ttf has only the emojis the app itself uses. Run this from
  the repository root after using a new one.
- assets/emoji/all.ttf and all.txt have every emoji. The app loads them when
  someone wants to pick one, or has got one that is not in the small font.

Needs fonttools and uharfbuzz. Give it NotoColorEmoji.ttf from
https://github.com/googlefonts/noto-emoji (v2.047), and the unpacked npm package
emojibase-data (v18.0.0) for the names:

    python3 tool/emoji.py NotoColorEmoji.ttf emojibase-data
"""
import json
import pathlib
import re
import sys

import uharfbuzz as hb
from fontTools import subset
from fontTools.ttLib import TTFont

noto, names = sys.argv[1:]


def save(path, unicodes, text=''):
    options = subset.Options(layout_features=['*'], notdef_outline=True)
    subsetter = subset.Subsetter(options)
    subsetter.populate(unicodes=unicodes, text=text)
    font = TTFont(noto)
    subsetter.subset(font)
    font.save(path)


EMOJI = re.compile('[\u2600-\u27bf\u2b00-\u2bff\U0001f000-\U0001faff]')
used = set()
for file in pathlib.Path('lib').rglob('*.dart'):
    used.update(EMOJI.findall(file.read_text(encoding='utf-8')))

used.discard('✓')  # In Onest, the app's own font.

missing = {c for c in used if ord(c) not in TTFont(noto).getBestCmap()}
if missing:
    sys.exit(f'Not in the font: {missing}')
save('assets/fonts/Emoji.ttf', [0xFE0F, *map(ord, used)])
# A test compares this list with the code.
pathlib.Path('tool/emoji.txt').write_text(
    ''.join(sorted(used)) + '\n', encoding='utf-8')

# Every emoji, without the skin tones. The groups are in the order of the
# buttons in lib/ui/emoji_picker.dart, with people next to the smileys.
face = hb.Face(hb.Blob.from_file_path(noto))
shaper = hb.Font(face)


def drawn(emoji):
    """Whether the font has one picture for it, and not several or a box."""
    buffer = hb.Buffer()
    buffer.add_str(emoji)
    buffer.guess_segment_properties()
    hb.shape(shaper, buffer)
    glyphs = [g.codepoint for g in buffer.glyph_infos]
    return len(glyphs) == 1 and glyphs[0] != 0


def read(language):
    file = pathlib.Path(names, language, 'data.json')
    return json.loads(file.read_text(encoding='utf-8'))


malay = {e['hexcode']: e for e in read('ms')}
lines, every = [], []
for group in [(0, 1), (3,), (4,), (6,), (5,), (7,), (8,), (9,)]:
    lines.append('#')
    found = [e for e in read('en') if e.get('group') in group]
    for e in sorted(found, key=lambda e: (e['group'], e['order'])):
        emoji = e['emoji']
        # Phones on version 0.6.0 refuse a longer one.
        if len(emoji.encode('utf-16-le')) > 32 or not drawn(emoji):
            continue
        also = malay.get(e['hexcode'], {})
        words = [*e.get('tags', []), also.get('label', ''), *also.get('tags', [])]
        said = set(re.findall(r'\w+', e['label'].lower()))
        extra = dict.fromkeys(
            w for w in re.findall(r'\w+', ' '.join(words).lower())
            if len(w) > 1 and w not in said)
        every.append(emoji)
        lines.append('\t'.join([emoji, e['label'], ' '.join(extra)]))

save('assets/emoji/all.ttf', [], ''.join(every) + '\ufe0f')
pathlib.Path('assets/emoji/all.txt').write_text(
    '\n'.join(lines) + '\n', encoding='utf-8')
print(len(every), 'emojis')
