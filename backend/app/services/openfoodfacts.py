import asyncio
import logging
import re
import unicodedata
from typing import NamedTuple

import httpx

from app.schemas.enrichment import OFFCandidate

logger = logging.getLogger(__name__)

# Search-a-licious: the legacy /cgi/search.pl answered 503 to about half of our requests
OFF_SEARCH_URL = "https://search.openfoodfacts.org/search"
# Search-a-licious only returns English category tags; the product API translates them
OFF_PRODUCT_URL = "https://world.openfoodfacts.org/api/v2/product"
OFF_SEARCH_FIELDS = "code,product_name,product_name_es,image_url,quantity,brands,stores"
OFF_USER_AGENT = "GroceryReceiptTracker/1.0 (github.com/albluqmun/grocery-receipt)"
OFF_TIMEOUT = 10.0
_UNTRANSLATED_PREFIX_RE = re.compile(r"^[a-z]{2}:")
_MAX_RETRIES = 3
_RETRY_STATUSES = {429, 502, 503, 504}

# Minimum delay between consecutive searches (OFF limit: 10 req/min)
REQUEST_DELAY = 6.0
# Minimum delay between product reads (OFF limit: 15 req/min)
PRODUCT_READ_DELAY = 4.0
# Shorter fragments ("ch", "b") would return unrelated products
_MIN_QUERY_LENGTH = 3

# Packaging and units on receipt names, which OFF product names do not carry
_NOISE_WORDS = frozenset(
    "pack pk bpk brick brik lata tarrina bandeja granel gr kg ml cl ud uds uni unidades".split()
)


class _Chain(NamedTuple):
    """How to recognise the own-brand products of a supermarket chain."""

    brands: tuple[str, ...]
    code_prefixes: tuple[str, ...] = ()


_CHAINS = {
    "mercadona": _Chain(
        ("mercadona", "hacendado", "deliplus", "bosque verde"), ("8480000", "8402001")
    ),
    "dia": _Chain(("dia", "día"), ("8480017",)),
    "carrefour": _Chain(("carrefour",), ("8431876", "3560070", "3560071")),
    "eroski": _Chain(("eroski",), ("8480010",)),
    "consum": _Chain(("consum",), ("8414807",)),
    "ahorramas": _Chain(("ahorramas", "alipende"), ("8421691",)),
    "spar": _Chain(("spar",), ("8480013",)),
    "euromadi": _Chain(("alteza",), ("8480024",)),
    "lidl": _Chain(("lidl", "milbona")),
    "aldi": _Chain(("aldi", "gutbio")),
    "alcampo": _Chain(("alcampo", "auchan")),
    "froiz": _Chain(("froiz",)),
    "bonpreu": _Chain(("bonpreu",)),
    "bonarea": _Chain(("bonarea",)),
}


class OFFError(Exception):
    """Open Food Facts could not answer (as opposed to answering with no results)."""


class OFFNotFoundError(OFFError):
    """Open Food Facts answered that the resource does not exist."""


def _build_query(name: str) -> str:
    """Reduce a receipt name to its product words.

    Every word has to match, so sizes, packaging and single-letter abbreviations are removed.
    Product words are never dropped: a broader query finds other products, not this one.
    """
    words = re.sub(r"[^\w\s]", " ", name.lower()).split()
    return " ".join(
        w for w in words if len(w) > 1 and w not in _NOISE_WORDS and not any(c.isdigit() for c in w)
    )


def _find_chain(text: str | None) -> str | None:
    """Return the chain named in a supermarket name, if known."""
    words = re.findall(r"\w+", (text or "").lower())
    return next((chain for chain in _CHAINS if chain in words), None)


def _own_brand_chain(candidate: OFFCandidate) -> str | None:
    """Return the chain whose own brand the candidate is, if any."""
    brand = f" {' '.join(re.findall(r'\w+', (candidate.brand or '').lower()))} "
    for name, chain in _CHAINS.items():
        if candidate.code.startswith(chain.code_prefixes) or any(
            f" {b} " in brand for b in chain.brands
        ):
            return name
    return None


def _chain_filter(name: str) -> str:
    """Lucene filter for what a chain sells.

    `stores` and `brands` are case sensitive and often empty, hence the spelling variants and
    the barcode prefixes.
    """
    chain = _CHAINS[name]
    stores = [f'"{v}"' for v in (name, name.title(), name.upper())]
    brands = [
        f'"xx:{v}"'
        for b in chain.brands
        for v in dict.fromkeys((b.replace(" ", "-"), b.title(), b.upper()))
    ]
    clauses = [f"stores:({' OR '.join(stores)})", f"brands:({' OR '.join(brands)})"]
    clauses += [f"code:{prefix}*" for prefix in chain.code_prefixes]
    return " OR ".join(clauses)


async def _get_json(url: str, params: dict, client: httpx.AsyncClient) -> dict:
    """GET an OFF endpoint, retrying on overload. Raises OFFError if it cannot answer."""
    headers = {"User-Agent": OFF_USER_AGENT}

    for attempt in range(_MAX_RETRIES):
        try:
            response = await client.get(url, params=params, headers=headers)
            if response.status_code not in _RETRY_STATUSES:
                if response.status_code == 404:
                    raise OFFNotFoundError(f"HTTP 404 from {url}")
                if response.status_code != 200:
                    raise OFFError(f"HTTP {response.status_code} from {url}")
                return response.json()
        except (httpx.HTTPError, ValueError) as exc:
            raise OFFError(f"Request to {url} failed: {exc!r}") from exc

        if attempt < _MAX_RETRIES - 1:
            wait = 2**attempt
            logger.warning(
                "OFF returned %d, retry %d/%d in %ds",
                response.status_code,
                attempt + 1,
                _MAX_RETRIES - 1,
                wait,
            )
            await asyncio.sleep(wait)

    raise OFFError(f"Max retries exhausted for {url}")


def _join(value: list[str] | str | None) -> str | None:
    """Flatten a multi-valued OFF field, dropping the language prefix of untranslated tags."""
    values = [value] if isinstance(value, str) else value or []
    return ", ".join(v.removeprefix("xx:") for v in values) or None


async def _do_search(query: str, max_results: int, client: httpx.AsyncClient) -> list[OFFCandidate]:
    params = {
        "q": query,
        "page_size": max_results,
        "langs": "es",
        "fields": OFF_SEARCH_FIELDS,
    }
    data = await _get_json(OFF_SEARCH_URL, params, client)
    if "hits" not in data:
        raise OFFError(f"Unexpected search response: {data.get('errors')}")

    return [
        OFFCandidate(
            code=hit["code"],
            product_name=name,
            image_url=hit.get("image_url"),
            quantity=hit.get("quantity"),
            brand=_join(hit.get("brands")),
            store=_join(hit.get("stores")),
        )
        for hit in data["hits"]
        if hit.get("code") and (name := hit.get("product_name_es") or hit.get("product_name"))
    ]


async def search_products(
    product_name: str,
    supermarket: str | None = None,
    max_results: int = 10,
    client: httpx.AsyncClient | None = None,
) -> list[OFFCandidate]:
    """Search Open Food Facts for product candidates.

    Looks first among what the supermarket sells and, if it has nothing, everywhere. Leaves out
    the own brands of other chains, which cannot be on this receipt.
    Raises OFFError if OFF cannot be queried.
    """
    if client is None:
        async with httpx.AsyncClient(timeout=OFF_TIMEOUT) as own_client:
            return await search_products(product_name, supermarket, max_results, own_client)

    query = _build_query(product_name)
    if len(query) < _MIN_QUERY_LENGTH:
        return []

    chain = _find_chain(supermarket)
    if chain is None:
        return await _do_search(query, max_results, client)

    async def search(q: str) -> list[OFFCandidate]:
        results = await _do_search(q, max_results, client)
        return [c for c in results if _own_brand_chain(c) in (None, chain)]

    results = await search(f"{query} AND ({_chain_filter(chain)})")
    if not results:
        await asyncio.sleep(REQUEST_DELAY)
        results = await search(query)
    return results


def _name_words(name: str) -> list[str]:
    """Split a name into words, ignoring case, accents and punctuation."""
    plain = unicodedata.normalize("NFKD", name.lower()).encode("ascii", "ignore").decode()
    return re.findall(r"\w+", plain)


def find_same_name(
    product_name: str, supermarket: str | None, candidates: list[OFFCandidate]
) -> OFFCandidate | None:
    """Return the candidate sold by the supermarket under the very name on the receipt, if any.

    OFF has many duplicates: prefers the own brand of the supermarket, then one with a picture.
    """
    chain = _find_chain(supermarket)
    if chain is None:
        return None

    words = _name_words(product_name)
    same = [
        c
        for c in candidates
        if _name_words(c.product_name) == words
        and (_own_brand_chain(c) == chain or chain in _name_words(c.store or ""))
    ]
    return max(
        same, key=lambda c: (_own_brand_chain(c) == chain, c.image_url is not None), default=None
    )


async def fetch_categories(code: str, client: httpx.AsyncClient) -> list[str]:
    """Return the Spanish category names of a product. Raises OFFError on failure."""
    try:
        data = await _get_json(
            f"{OFF_PRODUCT_URL}/{code}", {"fields": "categories_tags_es", "lc": "es"}, client
        )
    except OFFNotFoundError:
        # The search index can list products the product API no longer has
        return []
    names = data.get("product", {}).get("categories_tags_es", [])
    return [name for name in names if not _UNTRANSLATED_PREFIX_RE.match(name)]
