# E7: price evolution chart and purchase list

## Why

The product screen shows the price history as a three-column table where the supermarket is always
the same and the locality is missing. It is hard to see whether a price has gone up, when, or by
how much. The app exists to answer exactly that.

## Goals

- See at a glance how the price of a product has evolved, on a phone held upright.
- See where each purchase was made, including the locality.

Non-goals:

- Price per kilo. Receipts print the weight of loose produce but not of pre-packed trays, and the
  database does not record which prices are per kilo. Every price is shown in plain `€`.
- Special treatment for variable-weight trays (about 11 products). Their price moves with the
  weight, so their chart is noisy. Accepted.
- One line per store. Every receipt is from the same chain, and nearby purchases in different
  localities had the same price in 42 of 45 cases.
- For the chart: a full-screen or landscape button, pinch zoom and panning. Also dark mode and
  comparing products.

Anti-goal: a chart that suggests something that did not happen, such as a gradual rise between two
purchases or an axis with a single lonely dot.

## What the data looks like (2026-12-30)

- 405 products: 184 bought once, 221 bought on two or more dates.
- 72 of those 221 have never changed price.
- The most bought product has 39 purchases in 28 months but only 5 price changes.

## Approaches

- **A. `fl_chart` (chosen).** It provides axes, step lines, per-dot visibility and touch handling,
  and supports the Flutter version used in CI. Cost: one more dependency.
- **B. Draw it with `CustomPaint`.** No dependency and full control, but we would write and
  maintain axes, labels and gestures for a single chart.

## Backend

`GET /products/{id}/prices` adds `supermarket_locality: str | None` to each entry, taken from
`supermarkets.locality`. Order and the other fields stay the same. No migration.

## Product screen

```
┌──────────────────────────────┐
│ ←  Producto                  │
│ [img] LECHE ENTERA           │
│       Hacendado              │
│       Leche entera 1 L       │
│                              │
│ 1,15 €                       │  latest price
│ ▲ 0,20 € (21 %) desde jun 2024
│ [ 1 año | Todo ]             │  only with more than a year of history
│                              │
│ 1,15 €            ┌──────●   │
│ 1,05 €      ●─────┘          │
│ 0,95 € ─────┘                │
│        jun 24  sep 25  dic 26│
│                              │
│ Compras                   12 │
│ 15/12/2026            1,15 € │
│ Mercadona · Cádiz            │
│ ──────────────────────────── │
│ 28/09/2026            1,15 € │
│ Mercadona · Huelva  ▲ 0,10 € │
└──────────────────────────────┘
```

**Product.** A 56 px picture (or the current placeholder icon) beside the name, brand and OFF name,
so the chart fits on the first screen. Tapping the picture shows it across the screen, whole and on
a dark background; tapping anywhere or the close button closes it. Without a picture there is
nothing to open. In the search results, tapping still opens the product.

**Header.** The latest price in large type. Below, the difference between the price at the start of
the period and the latest one, in euros and as a whole percentage:

- Different: `▲ 0,20 € (21 %) desde jun 2024`, with `▼` when it went down.
- Equal, and never changed within the period: `Sin cambios desde jun 2024`.
- Equal, but it changed in between: `Igual que en jun 2024`.

**Period.** `1 año | Todo`, starting on `Todo`. It is shown only when more than 365 days separate
the first and the last purchase. `1 año` covers the 365 days that end on the last purchase, not
today, so a product that is no longer bought still has a chart. The period applies to the header,
the chart and the list. The choice is not remembered between visits.

**Chart.**

- One step line: a price holds until the next purchase with a different one. The horizontal axis is
  real time, so it always fits the screen width whatever the number of purchases.
- In `1 año` the line starts at the left edge with the price of the last purchase before the period.
- Dots only where the price changed, plus the last purchase.
- Touching or dragging selects the nearest purchase date, however far the finger is from it, and
  shows its price (every price, if there are several), date and store. It must not block the
  vertical scroll of the page.
- The vertical axis does not start at zero: it fits the prices shown, plus a small margin. When the
  price never changed, the line is centred with a single axis label.
- Three date labels: start, middle and end. Fixed height of about 190 px. It adapts when the phone
  is rotated.
- One line, one colour (the theme primary), no legend.

**List.** One row per purchase, newest first, with the number of purchases in the heading.

- Left: date as `dd/MM/yyyy` and, below, `Mercadona · Tomares`. Without locality, only the chain.
- Right: price and, below, `▲` or `▼` and the difference with the previous purchase date. Nothing
  when it is the same or it is the first date ever. The oldest date of a period still compares with
  the one before it, even though that one is not listed.
- The database keeps chain and locality in upper case. The app shows them capitalised, with Spanish
  connectors in lower case: `Jerez de la Frontera`.

**Special cases.**

| Case | What is shown |
|------|---------------|
| No purchases | `Sin histórico de compras.`, as today |
| One purchase | Price, date and store, and `Solo una compra. La gráfica aparecerá con la segunda.` No chart, no list |
| Several lines, all on the same date | Latest price, the list, and `La gráfica aparecerá cuando lo compres otro día.` No chart |

**Several prices on the same date.** A receipt can hold the same product twice at different prices
(10 dates, 4 products, all variable-weight trays). The API order within a receipt is arbitrary, so:

- The lowest price of the date stands for it in the header, the chart and the comparisons.
- The list keeps one row per line, and the count is of lines. Lines of the same date are never
  compared with each other.

## Accessibility

Colour never carries meaning alone: rises and falls always have an arrow, and screen readers get
"sube" or "baja". The chart has a text description, and the list holds the same data.

## Testing

- Backend: the endpoint returns the locality, and `null` when the supermarket has none.
- App logic, as pure functions without widgets: period cut and starting price, the three header
  texts, difference with the previous date, several prices on one date, which dots are shown,
  capitalisation.
- Widgets: the list, the period selector (hidden with a year or less), each special case, and opening
  and closing the picture.
- Manual check in Chrome at phone size, with a product bought many times, one bought once, one that
  never changed price, and one variable-weight tray.

## Left to the builder

File and widget names, axis tick values, exact spacing, tooltip style, the green used for falls, and
the maximum content width on a desktop browser.
