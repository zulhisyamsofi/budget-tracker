"""Draws the app icons. Run from the repository root; needs Pillow."""
from PIL import Image, ImageDraw

BG, YELLOW, BLUE, WHITE = '#F4F5F0', '#FFD84A', '#2450E0', '#FFFFFF'


def draw(size, scale, shape):
    """scale: how much of the icon the mark fills. shape: square, round or clear."""
    n = size * 4
    image = Image.new('RGBA', (n, n), BG if shape == 'square' else (0, 0, 0, 0))
    d = ImageDraw.Draw(image)
    if shape == 'round':
        d.rounded_rectangle((0, 0, n - 1, n - 1), n * 0.22, fill=BG)

    def at(x, y):  # The mark is drawn in a 100 x 100 box centred on the icon.
        return n / 2 + (x - 50) * n * scale / 100, n / 2 + (y - 50) * n * scale / 100

    def circle(x, y, r, colour):
        d.ellipse((*at(x - r, y - r), *at(x + r, y + r)), fill=colour)

    circle(33, 38, 32, YELLOW)
    circle(64, 58, 34, BLUE)
    tick = [(49, 59), (60, 70), (80, 47)]
    d.line([at(*p) for p in tick], fill=WHITE, width=round(n * scale * 0.08), joint='curve')
    for p in tick:
        circle(*p, 4, WHITE)
    return image.resize((size, size), Image.LANCZOS)


def save(image, path):
    image.save(path)


for name, size in (('192', 192), ('512', 512)):
    save(draw(size, 0.76, 'square').convert('RGB'), f'web/icons/Icon-{name}.png')
    save(draw(size, 0.6, 'square').convert('RGB'), f'web/icons/Icon-maskable-{name}.png')
save(draw(64, 0.92, 'round'), 'web/favicon.png')
res = 'android/app/src/main/res'
for name, k in (('mdpi', 1), ('hdpi', 1.5), ('xhdpi', 2), ('xxhdpi', 3), ('xxxhdpi', 4)):
    save(draw(round(48 * k), 0.78, 'round'), f'{res}/mipmap-{name}/ic_launcher.png')
    save(draw(round(108 * k), 0.5, 'clear'), f'{res}/mipmap-{name}/ic_launcher_foreground.png')
