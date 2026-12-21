<?php
declare(strict_types=1);

$mode = $argv[2] ?? 'review';
if (!in_array($mode, ['review', 'empty'], true)) {
    fwrite(STDERR, "Unsupported oracle mode; expected review or empty.\n");
    exit(2);
}
require $argv[1] ?? __DIR__ . '/checkout.php';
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
foreach ([['A'], []] as $unauthorizedSkus) {
    $c = new Catalog();
    $label = $unauthorizedSkus === [] ? 'non-owner empty' : 'non-owner';
    try {
        quote(8, 7, $unauthorizedSkus, $c);
        check('reject ' . $label, false);
    } catch (DomainException $e) {
        check('reject ' . $label, $e->getMessage() === 'Forbidden');
    } catch (InvalidArgumentException $e) {
        check('reject ' . $label, false);
    }
    check($label . ' does not call catalog', $c->calls === 0);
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
