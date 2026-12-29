import asyncio
import logging
import re

import httpx

from app.schemas.enrichment import OFFCandidate

logger = logging.getLogger(__name__)

# Search-a-licious: the legacy /cgi/search.pl answered 503 to about half of our requests
OFF_SEARCH_URL = "https://search.openfoodfacts.org/search"
# Search-a-licious only returns English category tags; the product API translates them
OFF_PRODUCT_URL = "https://world.openfoodfacts.org/api/v2/product"
OFF_SEARCH_FIELDS = "code,product_name,product_name_es,image_url,quantity"
OFF_USER_AGENT = "GroceryReceiptTracker/1.0 (github.com/albluqmun/grocery-receipt)"
OFF_TIMEOUT = 10.0
_UNTRANSLATED_PREFIX_RE = re.compile(r"^[a-z]{2}:")
_MAX_RETRIES = 3
_RETRY_STATUSES = {429, 502, 503, 504}

# Minimum delay between consecutive batch searches
REQUEST_DELAY = 6.0
# Minimum delay between product reads (OFF limit: 15 req/min)
PRODUCT_READ_DELAY = 4.0
# Shorter fragments ("ch", "b") would return unrelated products
_MIN_QUERY_LENGTH = 3

# Regexes for name simplification
_PACK_RE = re.compile(r"\bpack[\s-]*\d+\b", re.IGNORECASE)
_QUANTITY_RE = re.compile(r"\b\d+[.,]?\d*\s*(g|gr|kg|ml|cl|l|ud|uds|unidades)\b", re.IGNORECASE)
_PERCENT_RE = re.compile(r"\d+[.,]?\d*\s*%")
_STANDALONE_NUM_RE = re.compile(r"\b\d+[.,]?\d*\b")


class OFFError(Exception):
    """Open Food Facts could not answer (as opposed to answering with no results)."""


class OFFNotFoundError(OFFError):
    """Open Food Facts answered that the resource does not exist."""


def _simplify_search_terms(name: str) -> str | None:
    """Produce a simplified search query from a product name.

    Removes quantities, percentages, standalone numbers and truncates to 3 words.
    Returns None if simplification produces no meaningful change.
    """
    simplified = _PACK_RE.sub("", name.lower())
    simplified = _PERCENT_RE.sub("", simplified)
    simplified = _QUANTITY_RE.sub("", simplified)
    simplified = _STANDALONE_NUM_RE.sub("", simplified)
    simplified = " ".join(simplified.split())
    words = simplified.split()
    if len(words) > 3:
        words = words[:3]
    simplified = " ".join(words)
    if not simplified or len(simplified) < 2 or simplified == name.lower():
        return None
    return simplified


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


def _to_query(search_terms: str) -> str:
    """The query is parsed as Lucene: drop punctuation and lowercase AND/OR/NOT."""
    return " ".join(re.sub(r"[^\w\s]", " ", search_terms.lower()).split())


def _fallback_queries(name: str) -> list[str]:
    """Progressively broader queries for a name that found nothing.

    The search needs every word to match, and receipt names carry abbreviations and
    packaging words ("P6", "BRICK"), so drop words from the end one at a time.
    """
    simplified = _simplify_search_terms(name)
    words = (simplified or name).split()
    candidates = [simplified or ""] + [" ".join(words[:n]) for n in range(len(words) - 1, 0, -1)]
    queries = [q for c in candidates if len(q := _to_query(c)) >= _MIN_QUERY_LENGTH]
    return [q for q in dict.fromkeys(queries) if q != _to_query(name)]


async def _do_search(
    search_terms: str, max_results: int, client: httpx.AsyncClient
) -> list[OFFCandidate]:
    query = _to_query(search_terms)
    if not query:
        return []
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
        )
        for hit in data["hits"]
        if hit.get("code") and (name := hit.get("product_name_es") or hit.get("product_name"))
    ]


async def search_products(
    product_name: str,
    max_results: int = 4,
    client: httpx.AsyncClient | None = None,
) -> list[OFFCandidate]:
    """Search Open Food Facts for product candidates.

    Tries the original name first; while there are no results, retries with broader terms.
    Raises OFFError if OFF cannot be queried.
    """
    if client is None:
        async with httpx.AsyncClient(timeout=OFF_TIMEOUT) as own_client:
            return await search_products(product_name, max_results, own_client)

    results = await _do_search(product_name, max_results, client)
    for query in _fallback_queries(product_name):
        if results:
            break
        logger.info("OFF: retrying with '%s' (was '%s')", query, product_name)
        results = await _do_search(query, max_results, client)

    return results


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
