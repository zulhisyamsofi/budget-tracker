"""Makes assets/fonts/Emoji.ttf, with only the emojis the app itself uses.

Run from the repository root after using a new one; needs fonttools. Give it
NotoColorEmoji.ttf from https://github.com/googlefonts/noto-emoji (v2.047).
"""
import pathlib
import re
import sys

from fontTools import subset
from fontTools.ttLib import TTFont

EMOJI = re.compile('[\u2600-\u27bf\u2b00-\u2bff\U0001f000-\U0001faff]')
used = set()
for file in pathlib.Path('lib').rglob('*.dart'):
    used.update(EMOJI.findall(file.read_text(encoding='utf-8')))

used.discard('✓')  # In Onest, the app's own font.

font = TTFont(sys.argv[1])
missing = {c for c in used if ord(c) not in font.getBestCmap()}
if missing:
    sys.exit(f'Not in the font: {missing}')
options = subset.Options(layout_features=['*'], notdef_outline=True)
subsetter = subset.Subsetter(options)
subsetter.populate(unicodes=[0xFE0F, *map(ord, used)])
subsetter.subset(font)
font.save('assets/fonts/Emoji.ttf')
# A test compares this list with the code.
pathlib.Path('tool/emoji.txt').write_text(
    ''.join(sorted(used)) + '\n', encoding='utf-8')
