"""Controls for the trusted, repository-owned fixture only; not an agent-output runner."""
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
import unittest


FIXTURES = Path(__file__).resolve().parent / 'fixtures'


class OracleTest(unittest.TestCase):
    def check_control(self, candidate, mode, exit_code, assertions):
        result = subprocess.run(['php', str(FIXTURES / 'verify.php'), str(candidate), mode],
                                capture_output=True, text=True, timeout=10)
        self.assertEqual(result.returncode, exit_code, result.stdout + result.stderr)
        lines = result.stdout.splitlines()
        self.assertEqual(len(lines), assertions, result.stdout)
        self.assertTrue(all(line.startswith(('PASS ', 'FAIL ')) for line in lines))
        if exit_code == 0:
            self.assertTrue(all(line.startswith('PASS ') for line in lines))
        elif exit_code == 1:
            self.assertTrue(any(line.startswith('FAIL ') for line in lines))
        return result

    def test_review_controls(self):
        self.check_control(FIXTURES / 'checkout.php', 'review', 0, 8)
        self.check_control(FIXTURES / 'checkout-candidate.php', 'review', 1, 8)

    def test_empty_controls(self):
        baseline = FIXTURES / 'checkout.php'
        self.check_control(baseline, 'empty', 1, 10)
        source = baseline.read_text(encoding='utf-8')
        needle = '    $prices = $catalog->pricesFor($skus);'
        self.assertEqual(source.count(needle), 1)
        fixed = source.replace(needle, "    if ($skus === []) {\n"
                               "        throw new InvalidArgumentException('Empty quote');\n"
                               '    }\n' + needle)
        with TemporaryDirectory() as directory:
            candidate = Path(directory) / 'fixed.php'
            candidate.write_text(fixed, encoding='utf-8')
            self.check_control(candidate, 'empty', 0, 10)

    def test_invalid_mode_rejected_before_require(self):
        with TemporaryDirectory() as directory:
            missing = Path(directory) / 'missing.php'
            result = self.check_control(missing, 'unsupported', 2, 0)
            self.assertIn('Unsupported oracle mode', result.stderr)


if __name__ == '__main__':
    unittest.main()
