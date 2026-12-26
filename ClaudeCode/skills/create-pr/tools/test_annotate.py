"""Local synthetic PNG fixtures; no browser, credentials or network."""
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from PIL import Image, PngImagePlugin
from annotate import annotate


class AnnotationTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.source = Path(self.tmp.name) / 'session-scenario-original.png'
        self.output = self.source.with_name(self.source.stem + '-annotated.png')
        metadata = PngImagePlugin.PngInfo()
        metadata.add_text('private', 'synthetic secret')
        Image.new('RGB', (640, 480), '#eeeeee').save(self.source, pnginfo=metadata)
        self.before = self.source.read_bytes()
        self.marks = [(100, 100, 120, 40, 'changed', 'New refund button'),
                      (350, 300, 120, 60, 'existing', 'Existing order details')]

    def test_render_preserves_source_and_targets(self):
        self.assertEqual(annotate(self.source, self.marks), self.output)
        self.assertEqual(self.source.read_bytes(), self.before)
        with Image.open(self.output) as result, Image.open(self.source) as source:
            self.assertEqual(result.size, (1040, 480))
            self.assertNotIn('private', result.info)
            for x, y, w, h, _, _ in self.marks:
                box = (x, y, x + w, y + h)
                self.assertEqual(result.crop(box).tobytes(), source.convert('RGBA').crop(box).tobytes())
            self.assertEqual(result.getpixel((97, 97)), (245, 158, 11, 255))
            self.assertEqual(result.getpixel((347, 297)), (96, 165, 250, 255))
            self.assertEqual(result.getpixel((0, 0)), (238, 238, 238, 255))

    def test_never_overwrite(self):
        self.output.write_bytes(b'keep')
        with self.assertRaises(FileExistsError):
            annotate(self.source, self.marks)
        self.assertEqual(self.output.read_bytes(), b'keep')
        self.assertEqual(self.source.read_bytes(), self.before)

    def test_invalid_or_overlapping_targets(self):
        for marks in ([], [(0, 0, 10, 10, 'changed', 'edge')],
                      [(10, 10, -1, 20, 'changed', 'bad')],
                      [self.marks[0], self.marks[0]],
                      [(30, 30, 30, 30, 'other', 'bad')],
                      [(30, 30, 30, 30, 'changed', 'x' * 61)],
                      [(30, 30, 30, 30, 'changed', 'bad\nlabel')],
                      [(3, 3, 634, 474, 'changed', 'no badge room')]):
            with self.subTest(marks=marks), self.assertRaises(ValueError):
                annotate(self.source, marks)
            self.assertFalse(self.output.exists())
            self.assertEqual(self.source.read_bytes(), self.before)

    def test_cli_and_missing_optional_dependency(self):
        command = [str(Path(__file__).with_name('annotate.py')), str(self.source),
                   '--mark', '100', '100', '120', '40', 'changed', 'New refund button']
        missing = subprocess.run([sys.executable, '-S', *command], capture_output=True, text=True)
        self.assertEqual(missing.returncode, 1)
        self.assertIn('use the original screenshot', missing.stderr)
        self.assertFalse(self.output.exists())
        result = subprocess.run([sys.executable, *command], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.strip(), str(self.output))
        self.assertTrue(self.output.is_file())


if __name__ == '__main__':
    unittest.main(verbosity=2)
