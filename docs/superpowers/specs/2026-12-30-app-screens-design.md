# App screens: home, receipts and visual identity

Comes after E7 and before the deploy epic (E8).

## Why

The app only answers "has this product gone up?". The user also wants to look up what was bought on
a given day, and to move between a receipt and its products in both directions. It is a plain
lookup: no analysis, no totals per month. The app is also about to be deployed and still looks like
a Flutter template: all white, with the default icon and name.

There is one user, mostly on a phone held upright, in a browser.

## Goals

- From the home screen, reach a product by searching or a receipt by browsing.
- See what was bought on a day and how much was paid for it, and open the original PDF.
- Go from a receipt line to its product, and from a purchase to its receipt.
- Look like its logo, with colour only where it means something.

Non-goals:

- Editing anything in the app. The user does it from Swagger.
- The printed order of the receipt lines. It is not stored, and the user does not need it.
- Monthly totals, filters, sorting options, or searching inside receipts.
- Dark mode, native mobile or desktop builds, a new font.
- Keeping the search text in the URL.
- Price per kilo, as decided in E7: every price is plain `€`.

Anti-goals: colour everywhere, dozens of blue links on a receipt, or getting lost after hopping
between receipts and products.

## Constraints

- The repository is public. No real purchases or localities in code, tests or documents.
- The database is real and irreplaceable. The only migration adds an extension and touches no data.
- No system installs. Flutter is 3.41.7, in CI too, so new packages must support it.
- User-facing text in Spanish, everything else in English.

## What the data looks like (2026-12-30)

- 86 receipts, about 3 a month, all from one chain, all with a Drive file id and a locality. No two
  on the same date.
- 2 to 39 lines per receipt, 17 in the middle one. 75 receipts have a line whose quantity is not 1.
- 10 receipts have the same product on two lines.
- 184 of 405 products were bought only once.
- Searching `jamon` finds nothing and `jamón` finds 2. `queso` matches 21 and shows 20.

## Approaches

How the app gets the data of a receipt:

- **A. Extend the existing endpoints (chosen by the user).** One request per screen, so one loading
  and one error state. The receipt detail response grows, but fields are only added.
- **B. A new `GET /tickets/{id}/lines`.** The current detail barely changes and lines could be
  paginated, but the screen needs two requests and two loading states. It would pay off with
  hundreds of lines per receipt.

How the search ignores accents (builder's side, stated to the user):

- **The PostgreSQL `unaccent` extension (chosen).** Covers every letter. Needs a one-line migration.
  It is a trusted extension, so the database owner can install it without being a superuser.
- **`translate()` in the query.** No migration, but a list of letters to maintain by hand.

## Backend

**`GET /tickets`** — each item adds `supermarket`, an object with at least `name` and `locality`
(`SupermarketRead` fits). `supermarket_id` stays. Order (newest first) and pagination stay. Listing
must not load the lines: today the model loads lines, products and categories of every ticket.

**`GET /tickets/{id}`** — a new detail schema: everything in the list item plus `lines`:

```json
{
  "id": "…", "date": "2026-12-15", "total": "23.17", "drive_file_id": "…",
  "supermarket": {"name": "MERCADONA", "locality": "CÁDIZ"},
  "lines": [
    {"id": "…", "product_id": "…", "product_name": "LECHE ENTERA",
     "quantity": "6.000", "unit_price": "1.15", "line_total": "6.90"}
  ]
}
```

Lines come sorted by product name, ignoring case and accents, then by line id. The API sorts, so the
app does not have to.

**`GET /products/{id}/prices`** — each entry adds `ticket_id`.

**`GET /products?q=`** — ignores accents as well as case, in both directions (`jamon` finds `JAMÓN`
and `café` finds `CAFE`), on `name` and `off_name`. `%`, `_` and `\` are still literal.

**`PATCH /products/{id}`** — also accepts `off_image_url`: an `http` or `https` URL, or `null` to remove
the picture. Today it is ignored with a 200, so the user has no way to set a picture (191 of 405
products have none). A later Open Food Facts match still replaces it. Accepted.

**Migration 0007** — `CREATE EXTENSION IF NOT EXISTS unaccent`. The downgrade drops it.

## Look

The user chose this direction from three mockups and approved the screens on a clickable prototype
with invented data: [`2026-12-30-app-screens-mockup.html`](2026-12-30-app-screens-mockup.html). It
is a reference for layout, spacing and colour, not code to port.

The strong colour is only in the header. Each logo colour has one job:

| Colour | Hex | Job |
|---|---|---|
| Navy | `#182538` | Header, text, chart line |
| Blue | `#1E56F2` | What can be tapped: main button, outlined button, row chevrons |
| Orange | `#FFA41B` | A price went up |
| Green | `#12B370` | A price went down |

| Supporting colour | Hex |
|---|---|
| Page background | `#EEF2F8` |
| Cards, and their border | `#FFFFFF`, `#E0E6EF` |
| Secondary text | `#5B6779` |
| Rise pill: background, text | `#FFF1DC`, `#8A4A00` |
| Fall pill: background, text | `#DFF5EB`, `#0A6B43` |
| Selected period: background, text | `#E1E9FE`, `#1540B8` |

- Orange and green are too light for text or a bare arrow on white (contrast 2.0 and 2.7). Rises and
  falls are shown as a tinted pill with dark text and `▲` or `▼`. In the chart, the dots have a navy
  outline.
- Content goes in white cards with rounded corners. The logo always sits on a white rounded square
  when it is on navy, because its outline is navy.
- On wide screens the header spans the window and the content stays centred, at most 900 px wide as
  today. The search field and button of the home screen are narrower than that.

## Navigation

| URL | Screen |
|---|---|
| `/` | Home and search |
| `/tickets` | Receipt list |
| `/ticket/:id` | Receipt |
| `/product/:id` | Product |

They keep the `#` that Flutter uses by default (`/#/tickets`), so reloading works on any host.

- Every screen has its own URL, updated as the user moves. Reloading stays on the same screen, and
  the browser's back button works. Today a product does not change the URL, so reloading goes back
  to the search.
- Every screen but home has the same navy bar: back arrow, title (`Tickets`, `Ticket`, `Producto`)
  and the logo. The logo goes home and clears the search. The back arrow returns to the previous
  screen, or goes home when there is none, as after a reload.
- Known and accepted: go_router records the back arrow as one more step in the browser history. After
  receipt list, receipt and back arrow, the browser's back button opens the receipt again.
- Going back to the receipt list keeps the scroll position and the pages already loaded. Going back
  to home from a product keeps the search text and its results.
- The whole row is tappable, not only the name or the date, and it ends with a blue `›`.

## Screens

**Home**

```
┌──────────────────────────────┐   ┌──────────────────────────────┐
│██████████████████████████████│   │█┌────┐█┌──────────────────┐██│
│██████████┌────────┐██████████│   │█│logo│█│🔍 leche        × │██│
│██████████│  logo  │██████████│   │█└────┘█└──────────────────┘██│
│██████████└────────┘██████████│   │                              │
│███████ Grocery Receipt ██████│   │ ┌──────────────────────────┐ │
│█┌──────────────────────────┐█│   │ │[img] LECHE ENTERA      › │ │
│ │🔍 Buscar productos…      │ │   │ │      Hacendado           │ │
│ └──────────────────────────┘ │   │ │──────────────────────────│ │
│ [         Ver tickets      ] │   │ │[img] LECHE EVAPORADA   › │ │
└──────────────────────────────┘   └──────────────────────────────┘
          no search text                    with search text
```

- It replaces the current search screen. With the first character the header shrinks to a small logo
  and the search field, `Ver tickets` hides and the results take the rest of the screen. Clearing the
  text, with `×` or by hand, brings the full home screen back.
- The search field keeps focus and text while the header changes. It is no longer focused on
  arrival: on a phone the keyboard would cover `Ver tickets`.
- The small logo clears the search too.
- Nothing is searched with fewer than 3 characters: the results area says
  `Escribe al menos 3 caracteres.`
- Results keep today's content (picture, name, brand and OFF name), up to 100 instead of 20. When
  there are more, a line at the end says `Se muestran los 100 primeros. Escribe algo más para afinar.`
- `Sin resultados.` stays. `Escribe para buscar productos.` goes away.
- Everything must be reachable on a phone held sideways or with the keyboard open.

**Receipt list**

```
│ ←  Tickets            [logo] │
│ diciembre 2026               │
│ ┌──────────────────────────┐ │
│ │ Cádiz            23,17 € │ │
│ │ 15/12/2026             › │ │
│ │──────────────────────────│ │
│ │ Huelva           41,80 € │ │
│ │ 05/12/2026             › │ │
│ └──────────────────────────┘ │
│ noviembre 2026               │
```

- Newest first, 50 at a time. The next 50 load by themselves when the end is near. There are no page
  buttons.
- One heading per month with receipts, even when the month is split between two pages.
- Locality capitalised as in E7 (`Jerez de la Frontera`). Without locality, the chain.
- If the next page fails, what is loaded stays, with the error and a `Reintentar` button at the end.
- No receipts: `No hay tickets.`

**Receipt**

```
│ ←  Ticket             [logo] │
│ ┌──────────────────────────┐ │
│ │ Mercadona · Cádiz        │ │
│ │ 15/12/2026               │ │
│ │ 23,17 €                  │ │
│ │ [       ↗ Ver PDF      ] │ │
│ └──────────────────────────┘ │
│ ┌──────────────────────────┐ │
│ │ Productos              9 │ │
│ │ AGUACATE          1,62 € │ │
│ │ 0,410 × 3,95 €         › │ │
│ │──────────────────────────│ │
│ │ LECHE ENTERA      6,90 € │ │
│ │ 6 × 1,15 €             › │ │
```

- The right column is the amount paid for the line (`line_total`). Below the name, quantity × unit
  price, only when the quantity is not 1. Whole quantities have no decimals; the rest have three.
- The name is `products.name`: the raw name from the receipt, unless the product was renamed. Lines do
  not store a name of their own.
- One row per line, so a product can appear twice. The count is of lines.
- `Ver PDF` opens `https://drive.google.com/file/d/{drive_file_id}/view` in a new tab. The file stays
  private: Drive asks for an account with access. Without a Drive id the button is not shown.
- The total is the one printed on the receipt. It can differ from the sum of the lines, because
  discount lines are not stored. No explanation is shown.
- An unknown receipt says `No se ha encontrado el ticket.` Today every 404 talks about a product.

**Product**

What E7 built, on cards and with the new colours, plus:

- Each purchase row opens its receipt.
- The summary and the row differences use the rise and fall pills.
- The chart line is navy. The dot of a price change is orange if the price went up from the previous
  purchase date and green if it went down. The last purchase, when the price did not change, is white.
- **A product bought once now shows the purchase list with its single row**, instead of the date and
  store as plain text. Otherwise 184 products would have no way to reach their receipt. The price and
  `Solo una compra. La gráfica aparecerá con la segunda.` stay.

**Pictures from any site.** Flutter web can only draw a picture by itself when its host allows it
(CORS). Open Food Facts does, but the user may set a URL from any other site. In the results, the
product and the enlarged picture, `Image.network` must fall back to an HTML image element
(`WebHtmlElementStrategy.fallback`).

## Identity

- Name `Grocery Receipt` in the browser tab, the web manifest and the iOS home screen title.
- Favicon and app icons made from the logo on a white background. The maskable ones keep the logo
  inside the safe area. Theme colour navy, background colour the page background.
- A real description instead of `A new Flutter project.`
- The app locale is Spanish. Setting `lang` in `index.html` is not enough: Flutter overwrites it with
  the app locale at startup, and screen readers would read the texts as English.
- `logo.svg` moves from the repository root to the Flutter assets, as the only copy.

## Accessibility

- Rises and falls keep the arrow, and screen readers still get "sube" or "baja".
- The logo in the bar is announced as `Ir a la portada`, and the back arrow as `Atrás`.
- Text has a contrast of at least 4.5 with its background. Rows fit a narrow phone with large text.

## Testing

- **Backend**, against the real test database: the list has the store (with and without locality)
  and does not load lines; the detail has its lines sorted with accents and lower case mixed in, and
  keeps a repeated product; 404; `ticket_id` in the price history; the search with and without
  accents in both directions, and wildcards still literal; setting, removing and rejecting a picture
  URL; migration up and down.
- **App logic**, without widgets: month grouping across pages, quantity format, dot colours.
- **Widgets**: home before, during and after a search; the over-100 notice; the receipt list with a
  second page, a failed page and no receipts; the receipt with and without PDF, and not found; the
  single purchase product.
- **Navigation**: receipt to product to receipt and back; the logo from any screen; back after opening
  a URL directly.
- **By hand in Chrome at phone size**: reload and browser back on each screen, `Ver PDF`, the tab icon,
  a real receipt with weighed products, and a picture from a site other than Open Food Facts.

## New dependencies

`flutter_svg` for the logo, `url_launcher` for the PDF, and `flutter_localizations` (part of the Flutter
SDK) for the Spanish locale. The last one needs `intl` 0.20.2, so `intl` goes up from 0.19. Loading by
pages needs none.

## Left to the builder

File, widget and schema names, how the header shrinks, how close to the end the next page loads,
exact spacing and text sizes, icons, the tooltip style, and how the PNG icons are generated (without
installing anything on the system).
