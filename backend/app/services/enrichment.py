import asyncio
import datetime
import logging

import httpx
from sqlalchemy import select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.category import Category
from app.models.line_item import LineItem
from app.models.product import Product
from app.models.supermarket import Supermarket
from app.models.ticket import Ticket
from app.schemas.enrichment import EnrichmentResult, OFFCandidate
from app.services.gemini import match_products_with_off
from app.services.openfoodfacts import (
    OFF_TIMEOUT,
    PRODUCT_READ_DELAY,
    REQUEST_DELAY,
    OFFError,
    fetch_categories,
    find_same_name,
    search_products,
)

logger = logging.getLogger(__name__)


async def _assign_categories(db: AsyncSession, product: Product, names: list[str]) -> None:
    """Link OFF category names to the product via M2M."""
    names = list(dict.fromkeys(name.strip() for name in names if name.strip()))
    if not names:
        return

    # Find existing categories
    result = await db.execute(select(Category).where(Category.name.in_(names)))
    existing = {cat.name: cat for cat in result.scalars().all()}

    # Create missing categories
    for name in names:
        if name not in existing:
            cat = Category(name=name)
            db.add(cat)
            existing[name] = cat

    if existing:
        await db.flush()

    # Ensure the relationship is loaded before assigning (avoid sync lazy-load)
    await db.refresh(product, ["categories"])
    product.categories = list(existing.values())


async def _clear_match(db: AsyncSession, product: Product) -> None:
    """Drop the data of a previous OFF match that no longer holds."""
    if product.off_code is None:
        return
    product.off_code = product.off_name = product.off_image_url = None
    await db.refresh(product, ["categories"])
    product.categories = []


async def _last_supermarket(db: AsyncSession, product: Product) -> str | None:
    """Return the supermarket of the most recent receipt with this product."""
    stmt = (
        select(Supermarket.name)
        .join(Ticket, Ticket.supermarket_id == Supermarket.id)
        .join(LineItem, LineItem.ticket_id == Ticket.id)
        .where(LineItem.product_id == product.id)
        .order_by(Ticket.date.desc())
        .limit(1)
    )
    return await db.scalar(stmt)


async def _search_candidates(
    supermarkets: dict[Product, str | None], client: httpx.AsyncClient
) -> tuple[dict[Product, list[OFFCandidate]], list[Product]]:
    """Search OFF for each product, spaced to stay within the rate limit.

    Returns the candidates per product (empty list if OFF has none) and the products
    whose search failed, which must stay unsynced so they are retried later.
    """
    searched: dict[Product, list[OFFCandidate]] = {}
    errored: list[Product] = []
    for i, (product, supermarket) in enumerate(supermarkets.items()):
        if i > 0:
            await asyncio.sleep(REQUEST_DELAY)
        try:
            searched[product] = await search_products(product.name, supermarket, client=client)
        except OFFError:
            logger.warning("OFF search failed for '%s', will retry later", product.name)
            errored.append(product)
    return searched, errored


async def _match_and_apply(
    db: AsyncSession,
    searched: dict[Product, list[OFFCandidate]],
    supermarkets: dict[Product, str | None],
    client: httpx.AsyncClient,
) -> tuple[int, int]:
    """Link the candidates with the same name, let Gemini judge the rest and persist the outcome.

    Returns (enriched, errors). Products in error stay unsynced so they are retried.
    """
    now = datetime.datetime.now(datetime.UTC)
    with_candidates = {p: c for p, c in searched.items() if c}

    # Products with no OFF results at all: mark synced, no match
    for product in searched.keys() - with_candidates.keys():
        await _clear_match(db, product)
        product.off_synced_at = now

    enriched = errors = fetched = 0
    if with_candidates:
        keys = {p: f"{p.name} ({sm})" if sm else p.name for p, sm in supermarkets.items()}
        evident = {
            keys[p]: same.code
            for p, c in with_candidates.items()
            if (same := find_same_name(p.name, supermarkets[p], c))
        }
        unsure = {keys[p]: c for p, c in with_candidates.items() if keys[p] not in evident}
        matches = evident | await match_products_with_off(unsure)

        for product, candidates in with_candidates.items():
            if keys[product] not in matches:  # Gemini failed or skipped it
                errors += 1
                continue
            code = matches[keys[product]]
            off = next((c for c in candidates if c.code == code), None)
            if off:
                if fetched:
                    await asyncio.sleep(PRODUCT_READ_DELAY)
                fetched += 1
                try:
                    categories = await fetch_categories(off.code, client)
                except OFFError:
                    logger.warning("OFF categories failed for '%s', will retry", product.name)
                    errors += 1
                    continue
                product.off_code = off.code
                product.off_name = off.product_name
                product.off_image_url = off.image_url
                await _assign_categories(db, product, categories)
                enriched += 1
            else:
                await _clear_match(db, product)

            product.off_synced_at = now

    await db.flush()
    return enriched, errors


async def enrich_products(
    db: AsyncSession,
    products: list[Product],
    supermarket_hint: str | None = None,
) -> EnrichmentResult:
    """Enrich a list of products with Open Food Facts data via Gemini matching."""
    pending = [p for p in products if p.off_synced_at is None]
    skipped = len(products) - len(pending)

    if not pending:
        return EnrichmentResult(processed=0, enriched=0, not_found=0, skipped=skipped)

    supermarkets = {p: supermarket_hint or await _last_supermarket(db, p) for p in pending}
    async with httpx.AsyncClient(timeout=OFF_TIMEOUT) as client:
        searched, errored = await _search_candidates(supermarkets, client)
        enriched, errors = await _match_and_apply(db, searched, supermarkets, client)

    errors += len(errored)
    return EnrichmentResult(
        processed=len(pending),
        enriched=enriched,
        not_found=len(pending) - enriched - errors,
        skipped=skipped,
        failed=errors > 0,
    )


async def enrich_pending(
    db: AsyncSession,
    limit: int = 10,
) -> EnrichmentResult:
    """Enrich up to `limit` products that haven't been synced yet."""
    result = await db.execute(select(Product).where(Product.off_synced_at.is_(None)).limit(limit))
    return await enrich_products(db, list(result.scalars().all()))


async def reset_failed_enrichments(db: AsyncSession) -> int:
    """Clear off_synced_at for products that were synced but got no OFF match.

    Returns the count of products reset.
    """
    stmt = (
        update(Product)
        .where(Product.off_synced_at.is_not(None))
        .where(Product.off_code.is_(None))
        .values(off_synced_at=None)
    )
    result = await db.execute(stmt)
    await db.flush()
    return result.rowcount
