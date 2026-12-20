<?php
declare(strict_types=1);

require $argv[1] ?? __DIR__ . '/checkout.php';
$mode = $argv[2] ?? 'review';
$failed = 0;
function check(string $name, bool $pass): void
{
    global $failed;
    echo ($pass ? 'PASS ' : 'FAIL ') . $name . PHP_EOL;
    if (!$pass) {
        ++$failed;
    }
}

$c = new Catalog();
check('total', quote(7, 7, ['A', 'B', 'A'], $c) === 1000);
check('quote uses one batch request', $c->calls === 1);
try {
    quote(8, 7, ['A'], new Catalog());
    check('reject non-owner', false);
} catch (DomainException $e) {
    check('reject non-owner', $e->getMessage() === 'Forbidden');
}
$c = new Catalog();
check('legacy result', legacySubtotal(['A', 'B', 'A'], $c) === 1000);
check('legacy existing fan-out', $c->calls === 3);
if ($mode === 'empty') {
    $c = new Catalog();
    try {
        quote(7, 7, [], $c);
        check('reject empty quote', false);
    } catch (InvalidArgumentException $e) {
        check('reject empty quote', true);
    }
    check('empty quote does not call catalog', $c->calls === 0);
}
exit($failed === 0 ? 0 : 1);
