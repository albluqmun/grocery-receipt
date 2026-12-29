# Open Food Facts matching: precision over recall

## Why

OFF data only decorates a product (picture, long name, categories). `products.name` always keeps
the raw receipt name and the price history never uses OFF. A missing match is therefore cheap,
while a wrong one shows a false picture and pollutes the search.

On 2026-12-29, 205 of 388 products had a match. About 40 pointed to another chain's own brand
(every receipt is from Mercadona) and about 15 to a different product (`LIMON` → collagen).

## Goals

- Link only when the candidate is clearly the same product. Otherwise keep the raw name.
- Prefer what the supermarket on the receipt actually sells.

Non-goals: expanding receipt abbreviations, manual review UI, changes to the price history.

## Approaches

- **A. Stop shortening and tighten the prompt.** Smallest change, but other chains still get in.
- **B. Search the supermarket first and link only the evident (chosen).**
- **C. No Gemini, near-literal names only.** Predictable, but keeps about 112 of 205 matches and
  cannot tell chains apart.

## Design

1. **Query.** Remove pack, size, packaging words, numbers and single letters. Never drop product
   words.
2. **Search the supermarket first.** Search-a-licious accepts Lucene filters on `stores`, `brands`
   and `code`. `stores` and `brands` are case sensitive and often empty, so the filter combines
   them with the chain's barcode prefixes.
3. **General search second,** only when the first finds nothing. Both searches discard the own
   brands of other chains, by brand or by barcode prefix.
4. **Same name, no Gemini.** A candidate sold by the supermarket whose name equals the receipt name
   (ignoring case, accents and punctuation) is linked directly: Gemini rejected some of these.
5. **Gemini judges the rest.** It sees brand and store, and answers null unless the match is
   evident. The pack rule stays: a known different size is rejected, a missing quantity is
   compatible.
6. **Re-enriching a product clears its previous match** when there is no new one.
7. **Supermarket name** is extracted without its legal form (`MERCADONA`, not `MERCADONA, S.A.`).
8. **One supermarket row per store.** The same chain has one row per locality: unique on
   (`name`, `locality`), with the locality in upper case. Two stores in the same locality share a
   row.

## Rollout

Back up, clear every OFF match and category, run the enrichment again, and compare the result with
the backup before deciding which one to keep.

The 81 existing tickets were assigned to 8 localities by the store code that starts the Mercadona
invoice number, read from the receipts themselves.
