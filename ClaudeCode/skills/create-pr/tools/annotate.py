"""Optional offline QA screenshot callouts; no browser or network access."""
import argparse
from pathlib import Path
import sys

COLORS = {'changed': '#f59e0b', 'existing': '#60a5fa'}
MAX_PIXELS = 16_000_000
MAX_MARKS = 8


def intersects(a, b):
    # Half-open rectangles.
    return a[0] < b[2] and b[0] < a[2] and a[1] < b[3] and b[1] < a[3]


def inside(rect, width, height):
    return 0 <= rect[0] < rect[2] <= width and 0 <= rect[1] < rect[3] <= height


def annotate(source, marks):
    from PIL import Image, ImageDraw, ImageFont

    if source.suffix.lower() != '.png' or not source.is_file():
        raise ValueError('select an existing PNG screenshot')
    if not 1 <= len(marks) <= MAX_MARKS:
        raise ValueError('provide 1 to 8 marks')
    destination = source.with_name(source.stem + '-annotated.png')
    with Image.open(source, formats=['PNG']) as original:
        width, height = original.size
        if width * height > MAX_PIXELS or getattr(original, 'n_frames', 1) != 1:
            raise ValueError('screenshot is too large or animated')
        # Use a fresh canvas; never carry over source metadata or URL strings.
        pixels = original.convert('RGBA')
    font = ImageFont.load_default(size=18)
    pad, badge, gap, stroke = 12, 28, 5, 3
    boxes, labels, badges = [], [], []
    for x, y, w, h, kind, label in marks:
        x, y, w, h = map(int, (x, y, w, h))
        if kind not in COLORS or not (1 <= len(label) <= 60 and label.isascii()
                                     and label.isprintable() and label.strip()):
            raise ValueError('use changed/existing and a short plain English label')
        target = (x, y, x + w, y + h)
        rect = (x - stroke, y - stroke, x + w + stroke, y + h + stroke)
        if not inside(target, width, height) or not inside(rect, width, height):
            raise ValueError('target needs room for its outline within the screenshot')
        if any(intersects(rect, other) for other in boxes):
            raise ValueError('target outlines overlap; use fewer marks')
        boxes.append(rect)
        labels.append((COLORS[kind], label))
    # Place number badges outside all targets; fail instead of hiding marked UI.
    for left, top, right, bottom in boxes:
        candidates = [(right + gap, top), (left - gap - badge, top),
                      (left, top - gap - badge), (left, bottom + gap)]
        for x, y in candidates:
            candidate = (x, y, x + badge, y + badge)
            if inside(candidate, width, height) and not any(
                    intersects(candidate, r) for r in boxes + badges):
                badges.append(candidate)
                break
        else:
            raise ValueError('no room for a callout badge; use fewer marks')
    # Labels go in a separate legend, never on top of screenshot content.
    legend_width = 400
    line_height = 24
    rows = []
    for color, label in labels:
        lines = []
        line = ''
        for word in label.split():
            candidate = (line + ' ' + word).strip()
            if font.getlength(candidate) > legend_width - 3 * pad - badge:
                if not line or font.getlength(word) > legend_width - 3 * pad - badge:
                    raise ValueError('label is too wide; shorten it')
                lines.append(line)
                line = word
            else:
                line = candidate
        lines.append(line)
        rows.append((color, lines, max(badge, len(lines) * line_height) + pad))
    canvas_height = max(height, 2 * pad + 30 + sum(row[2] for row in rows))
    if (width + legend_width) * canvas_height > MAX_PIXELS * 2:
        raise ValueError('annotated screenshot would be too large')
    canvas = Image.new('RGBA', (width + legend_width, canvas_height), '#ffffff')
    canvas.paste(pixels, (0, 0))
    draw = ImageDraw.Draw(canvas)

    def number(rect, color, index):
        x0, y0, x1, y1 = rect
        draw.rectangle((x0, y0, x1 - 1, y1 - 1), fill=color)
        draw.text(((x0 + x1) / 2, (y0 + y1) / 2), str(index),
                  font=font, fill='#111111', anchor='mm')

    draw.text((width + pad, pad), 'Callouts', font=font, fill='#111111')
    y = pad + 30
    for index, (rect, marker, row) in enumerate(zip(boxes, badges, rows), 1):
        color, lines, row_height = row
        x0, y0, x1, y1 = rect
        draw.rectangle((x0, y0, x1 - 1, y1 - 1), outline=color, width=stroke)
        number(marker, color, index)
        number((width + pad, y, width + pad + badge, y + badge), color, index)
        for line_index, line in enumerate(lines):
            draw.text((width + 2 * pad + badge, y + line_index * line_height),
                      line, font=font, fill='#111111')
        y += row_height
    # Exclusive creation prevents overwriting an original or previous derivative.
    with destination.open('xb') as output:
        try:
            canvas.save(output, format='PNG')
        except BaseException:
            output.close()
            destination.unlink()
            raise
    return destination


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('--mark', nargs=6, action='append', required=True,
                        metavar=('X', 'Y', 'W', 'H', 'KIND', 'LABEL'))
    args = parser.parse_args(argv)
    try:
        from PIL import ImageFont
        ImageFont.load_default(size=18)
    except (ImportError, TypeError, OSError):
        print('Optional Pillow 10.1+ with font support unavailable; use the original screenshot.',
              file=sys.stderr)
        return 1
    try:
        print(annotate(args.source, args.mark))
    except (ValueError, OSError, OverflowError) as exc:
        print(f'Annotation unavailable: {exc}; use the original screenshot.', file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
