import json
import logging
import re

import httpx
from google import genai
from google.genai import types
from google.genai.errors import APIError as GeminiAPIError
from pydantic import ValidationError

from app.core.config import settings
from app.schemas.enrichment import OFFCandidate
from app.schemas.receipt import ExtractedReceipt


class ReceiptParseError(ValueError):
    """Raised when Gemini's response cannot be parsed into ExtractedReceipt."""


logger = logging.getLogger(__name__)

EXTRACTION_PROMPT = (
    "Extract data from this Spanish supermarket receipt as JSON.\n\n"
    "CRITICAL — numeric format rules (apply to ALL numeric fields):\n"
    "- Output ONLY plain numbers with dot decimal separator.\n"
    "- NEVER include units (kg, €/kg, g, ml, l, ud) in any value.\n"
    "- NEVER use comma as decimal separator.\n"
    "- Convert weight strings: '0,166 kg' → 0.166, '1,84 €/kg' → 1.84\n\n"
    "Header fields:\n"
    "- supermarket_name: chain name without its legal form "
    "(MERCADONA, never 'MERCADONA, S.A.')\n"
    "- supermarket_locality: city from the address, or null\n"
    "- invoice_number: code after 'FACTURA SIMPLIFICADA:' "
    "(e.g. '3923-014-675403'), or null\n"
    "- date: YYYY-MM-DD\n"
    "- total: the TOTAL (€) amount (not subtotals, not tax breakdown)\n\n"
    "Line items — examples:\n\n"
    "By-unit: '1 QUESO CURADO  4,78'\n"
    '  → {"product_name":"QUESO CURADO","quantity":1,'
    '"unit_price":4.78,"line_total":4.78}\n\n'
    "By-weight: '1 BANANA / 1,168 kg  1,45 €/kg  1,68'\n"
    "  For by-weight items, extract the kg amount as quantity "
    "and the €/kg rate as unit_price, both as plain numbers:\n"
    '  → {"product_name":"BANANA","quantity":1.168,'
    '"unit_price":1.45,"line_total":1.68}\n\n'
    "WRONG (never do this):\n"
    '  {"quantity":"0,166 kg","unit_price":"1,84 €/kg"}\n'
    "RIGHT:\n"
    '  {"quantity":0.166,"unit_price":1.84}\n\n'
    "Other rules:\n"
    "- Exclude parking, discounts, coupons, and non-product lines."
)


_client: genai.Client | None = None


def _get_client() -> genai.Client:
    global _client
    if _client is None:
        # Without an explicit timeout a stalled request hangs forever
        _client = genai.Client(
            api_key=settings.gemini_api_key,
            http_options=types.HttpOptions(
                timeout=settings.gemini_timeout_seconds * 1000,
                retry_options=types.HttpRetryOptions(attempts=2),
            ),
        )
    return _client


_UNIT_SUFFIX_RE = re.compile(r'"(\d+(?:[.,]\d+)?)\s*(?:kg|€/kg|g|ml|l|ud)"', re.IGNORECASE)
_DECIMAL_COMMA_RE = re.compile(r'"(\d+),(\d+)"')


def _sanitize_numeric_values(raw: str) -> str:
    """Fix common Gemini quirks in numeric JSON string values.

    - Unit suffixes (may include comma decimals): "0,166 kg" → "0.166"
    - European decimal commas: "22,74" → "22.74"

    Unit suffixes are stripped first so that "0,166 kg" becomes "0,166",
    then the comma-to-dot pass converts it to "0.166".
    """
    fixed = _UNIT_SUFFIX_RE.sub(r'"\1"', raw)
    fixed = _DECIMAL_COMMA_RE.sub(r'"\1.\2"', fixed)
    if fixed != raw:
        logger.debug("Sanitized numeric values in Gemini response")
    return fixed


async def extract_receipt_from_pdf(pdf_bytes: bytes) -> ExtractedReceipt:
    """Send a receipt PDF to Gemini and return structured extraction."""
    logger.info("Sending PDF (%d bytes) to Gemini model=%s", len(pdf_bytes), settings.gemini_model)
    client = _get_client()

    response = await client.aio.models.generate_content(
        model=settings.gemini_model,
        contents=[
            types.Part.from_bytes(data=pdf_bytes, mime_type="application/pdf"),
            EXTRACTION_PROMPT,
        ],
        config=types.GenerateContentConfig(
            response_mime_type="application/json",
            response_schema=ExtractedReceipt,
        ),
    )

    raw_json = _sanitize_numeric_values(response.text)
    try:
        result = ExtractedReceipt.model_validate_json(raw_json)
    except ValidationError as exc:
        logger.error("Failed to parse Gemini response: %s", exc)
        logger.debug("Raw Gemini JSON: %s", raw_json)
        raise ReceiptParseError(str(exc)) from exc
    logger.info(
        "Gemini extracted: supermarket=%s, date=%s, total=%s, line_items=%d",
        result.supermarket_name,
        result.date,
        result.total,
        len(result.line_items),
    )
    return result


MATCHING_PROMPT_TEMPLATE = (
    "You are matching abbreviated Spanish supermarket receipt product names "
    "to Open Food Facts product entries. The supermarket, when known, is in parentheses.\n\n"
    "For each product below, answer with the code of the candidate that is evidently the same "
    "product, or null. A wrong match is worse than no match: when in doubt, answer null.\n"
    "Matching rules:\n"
    "- It must be the same product, not something made from it or flavoured with it: LIMON, "
    "KIWI or FRAMBUESA alone are fresh fruit, never a juice, jam, yogurt or supplement.\n"
    "- It must agree with every detail the receipt name states (brand, flavour, variant, "
    "percentage...): SOJA ALPRO is not a Hacendado yogurt.\n"
    "- Reject a candidate that adds a variant the receipt name does not state (wholemeal, "
    "light, lactose free, marinated, another flavour or ingredient).\n"
    "- Differences in wording are not doubts. Accept plurals, word order, spelled-out "
    "abbreviations, the brand, and words that merely describe the same product: PAN BLANCO is "
    "'Pan de molde blanco', LECHE SEMI is 'Leche semidesnatada', KIWI VERDE is 'Kiwis verdes', "
    "COLA CAO is 'Cola Cao Original'.\n"
    "- Reject a candidate whose brand is the own brand of a different supermarket.\n"
    "- A single unit and a pack are different products. Reject a candidate whose "
    "quantity shows a different size or pack than the receipt name states.\n"
    "- A candidate with no quantity counts as size-compatible: ignore pack marks (P6, PK6, X6, "
    "PACK-3) when comparing with it. LECHE SEMI P6 is 'Leche semidesnatada' with no quantity.\n"
    "- If the receipt name states no size, any size is acceptable.\n"
    "- Several valid candidates are not a doubt either: OFF has many duplicates. Choose the "
    "plainest one ('natural' and 'original' are plain versions), preferring the own brand of "
    "the supermarket.\n\n"
    "Respond ONLY with a JSON object mapping each product name, exactly as given, to the chosen "
    "code (string) or null. Example: "
    '{{"LECHE ENTERA (MERCADONA)": "8480000123456", "UNKNOWN PRODUCT": null}}\n\n'
    "Products:\n{products_block}"
)


# The model leaves far more products unmatched when asked about many at once
MATCH_BATCH_SIZE = 10


async def match_products_with_off(
    candidates: dict[str, list[OFFCandidate]],
) -> dict[str, str | None]:
    """Use Gemini to select the best OFF match for each product, in batches.

    Products of a failed batch are absent from the result, unlike unmatched ones (None).
    """
    items = list(candidates.items())
    matches: dict[str, str | None] = {}
    for start in range(0, len(items), MATCH_BATCH_SIZE):
        batch = dict(items[start : start + MATCH_BATCH_SIZE])
        matches |= await _match_batch(batch)
    return matches


async def _match_batch(candidates: dict[str, list[OFFCandidate]]) -> dict[str, str | None]:
    """Match a single batch. Returns empty dict on error."""
    lines = []
    for i, (name, options) in enumerate(candidates.items(), 1):
        options_str = ", ".join(
            json.dumps(
                {"code": o.code, "name": o.product_name}
                | o.model_dump(include={"quantity", "brand", "store"}, exclude_none=True),
                ensure_ascii=False,
            )
            for o in options
        )
        lines.append(f"{i}. {name} -> [{options_str}]")

    products_block = "\n".join(lines)
    prompt = MATCHING_PROMPT_TEMPLATE.format(products_block=products_block)

    response = None
    try:
        client = _get_client()
        response = await client.aio.models.generate_content(
            model=settings.gemini_model,
            contents=[prompt],
            config=types.GenerateContentConfig(
                response_mime_type="application/json",
            ),
        )
        parsed = json.loads(response.text)
    except (GeminiAPIError, httpx.HTTPError):
        logger.warning("Gemini API error during OFF matching", exc_info=True)
        return {}
    except (json.JSONDecodeError, ValueError):
        logger.error("Failed to parse Gemini matching response")
        logger.debug("Raw Gemini matching response: %s", response.text if response else None)
        return {}
    if not isinstance(parsed, dict):
        logger.error("Gemini matching response is not a JSON object")
        logger.debug("Raw Gemini matching response: %r", parsed)
        return {}
    return parsed
