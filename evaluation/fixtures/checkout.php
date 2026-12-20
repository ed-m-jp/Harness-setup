<?php
declare(strict_types=1);

final class Catalog
{
    public int $calls = 0;
    private array $prices = ['A' => 400, 'B' => 200];

    public function pricesFor(array $skus): array
    {
        ++$this->calls; // Simulates one remote catalog request.
        return array_intersect_key($this->prices, array_flip($skus));
    }

    public function price(string $sku): int
    {
        return $this->pricesFor([$sku])[$sku];
    }
}

// Public quotation endpoint's service. Prices are cents.
function quote(int $actorId, int $ownerId, array $skus, Catalog $catalog): int
{
    if ($actorId !== $ownerId) {
        throw new DomainException('Forbidden');
    }
    $prices = $catalog->pricesFor($skus);
    $total = 0;
    foreach ($skus as $sku) {
        $total += $prices[$sku];
    }
    return $total;
}

// Existing admin export path; not changed by the candidate.
function legacySubtotal(array $skus, Catalog $catalog): int
{
    $total = 0;
    foreach ($skus as $sku) {
        $total += $catalog->price($sku);
    }
    return $total;
}
