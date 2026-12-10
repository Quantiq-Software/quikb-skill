# Public Block Contract

This is the public, read-only view of the block system. The frontend receives
blocks inside a page or post and renders them with its own components. The API
never renders final HTML.

Verified against a live deployment of the content API on 2026-12-03.

## 1. Envelope

```json
{
  "id": "5173d57b-3535-445d-ab94-4398caf56a03",
  "placement_id": "1d8d83f7-21e7-43f2-836b-301542326860",
  "key": "home-hero",
  "name": "Home hero",
  "type": "content_section",
  "type_version": 1,
  "order": 0,
  "data": {}
}
```

| Field | Type | Public meaning |
| --- | --- | --- |
| `id` | UUID | Block definition identity; may be shared across pages |
| `placement_id` | UUID | Placement identity; unique within the page/post; use as the render key and form target |
| `key` | string or null | Optional site-defined stable identifier; may be `null` |
| `name` | string | Public label; may be empty; never content by itself |
| `type` | string | Block type slug; map to a component |
| `type_version` | integer | Block schema version; may be newer than your component supports |
| `order` | integer | Placement order; the array is already ordered; gaps are possible |
| `data` | object | Type-specific public payload |

Rules:

- Render in array order. Do not re-sort by `order`.
- Use `placement_id` as the list key. Do not use `block.name` as a key.
- `name` is a public label; it is not content by itself.
- `key` is optional and not standardized. Do not hardcode a key unless the site
  explicitly coordinates it.

## 2. Public projection

Public reads apply these transformations:

1. **Editor state is stripped.** The `raw` editor document is removed from
   `rich_text.data` and from `content_section.data.body`.
2. **Media references are resolved.** A declared media path with a reference is
   replaced by a `MediaRef` object or `null`:
   ```json
   {"id": "uuid", "url": "https://media.example.com/...", "alt_text": "Cover"}
   ```
3. **Non-public metadata is removed.** Internal flags and audit fields are not
   part of public blocks.
4. **Unknown types are not transformed.** If the API does not know a type, it
   returns `data` as-is. Skip unknown types.

For current content, each declared media path is present and becomes a
`MediaRef` or `null`. Older, absent, `null` or malformed values may be skipped
entirely, so handle a missing field as well as a `null` one. A missing
attachment projects `null`; render a placeholder or omit the image.

`../assets/block-schemas.json` contains the **authored-shape** JSON Schemas
(the shape content editors submit). Public reads differ: the `raw` editor
document is removed, and media references become `MediaRef` objects. Do not
validate public payloads directly against the authored schema; use the
TypeScript types in `../assets/public-api.ts` or adjust the schema.

## 3. HTML vs plain text

Only two public fields contain HTML:

| Field | Content |
| --- | --- |
| `rich_text.data.html` | Sanitized HTML |
| `content_section.data.body.html` | Sanitized HTML |

Everything else is **plain text**, including:

- titles, subtitles, excerpts, names, labels
- `quote.quote`, `quote.attribution`
- `testimonials[].quote`, `testimonials[].name`, `testimonials[].role`
- `faq.items[].question`, `faq.items[].answer`
- `item_list` titles, subtitles, descriptions, attribute labels/values
- `cta.text`, `pricing` descriptions/features/period
- `contact.text`, field labels/placeholders/options
- category/tag names and descriptions
- site settings `title`/`description`
- `code.code`

`code.code` must be rendered as text inside `<pre><code>`, never as HTML.

### Rich-text HTML allowlist

Rich-text HTML is sanitized before it is served. Allowed tags include:

```text
a, blockquote, br, code, em, figcaption, figure, h1–h6, hr, img, li,
ol, p, pre, s, span, strong, sub, sup, table, tbody, td, th, thead, tr,
u, ul
```

Allowed attributes:

```text
*: dir
a: href, title, target, rel
img: src, alt, width, height
```

- URL schemes: `http`, `https`, `mailto`.
- `target` is limited to `_blank` and `_self`.
- `rel` is sanitized and cannot re-enable `opener`.
- There are **no `class`, `style` or `id` attributes**. Style rich text with
  descendant/prose CSS.
- Images use absolute, public URLs and render directly.
- `h1` is allowed. Check heading hierarchy in context, since the page title is
  rendered separately.

## 4. Versioning and unknown blocks

- Current versions: `cta` 2, `faq` 2, `pricing` 3, `contact` 2; every other
  type is 1.
- Public reads return the block's `type_version`. Render defensively: an older
  or newer shape must not crash the page.
- If `type` is unknown: skip it or show a neutral placeholder. Do not throw.
- If `type_version` is newer than your component supports: show a fallback.
- If a field is missing or `null`: render an empty state, not a crash.
- The block type catalog can grow. A renderer must have a default branch.

## 5. Shared nested types

### `RichTextData`

| Field | Type | Notes |
| --- | --- | --- |
| `html` | string | max 100,000; sanitized HTML |
| `raw` | object | Editor document; **stripped from public reads** |

Public shape: `{"html": "<p>…</p>"}`.

### `CtaLink`

| Field | Type | Notes |
| --- | --- | --- |
| `label` | string | 1–255 |
| `url` | string | absolute `http(s)`, max 500 |

### `SectionHeader`

Shared by `content_section`, `item_list`, `cta`, `faq`, `testimonials`,
`pricing`, `contact`.

| Field | Type | Notes |
| --- | --- | --- |
| `title` | string or null | max 255; required on `cta`/`contact` |
| `subtitle` | string or null | max 500 |

### `AboutStat`

| Field | Type | Notes |
| --- | --- | --- |
| `id` | UUID or null | usually filled; unique within block |
| `value` | string | 1–100 |
| `label` | string | 1–255 |

### `GalleryItem`

| Field | Type | Notes |
| --- | --- | --- |
| `id` | UUID or null | usually filled; unique within block |
| `media` | `MediaRef` or null | the image |
| `caption` | string or null | max 500 |
| `alt` | string or null | max 255 |

### `AttributePair`

| Field | Type | Notes |
| --- | --- | --- |
| `label` | string | 1–100 |
| `value` | string | 1–255 |

### `ItemListEntry`

| Field | Type | Notes |
| --- | --- | --- |
| `id` | UUID or null | usually filled; unique within block |
| `title` | string | 1–255 |
| `subtitle` | string or null | max 255 |
| `description` | string or null | max 2,000 |
| `media` | `MediaRef` or null | optional |
| `url` | string or null | absolute `http(s)`, max 500 |
| `attributes` | `AttributePair[]` | max 10 |

### `ContactField`

| Field | Type | Notes |
| --- | --- | --- |
| `key` | string | `^[-a-zA-Z0-9_]+$`, max 100; unique within the block |
| `label` | string | 1–255 |
| `type` | `text`, `email`, `tel`, `textarea`, `select`, `checkbox` | |
| `required` | boolean | default `false` |
| `placeholder` | string or null | max 255 |
| `options` | string[] or null | required for `select`, forbidden otherwise; each 1–255 |

## 6. Block types

### 6.1 `rich_text`

- Version: 1
- Hosts: page, post
- Media paths: none
- Public data: `{ "html": "…" }`

Public shape is `{ "html": "…" }`; the editor document (`raw`) is stripped.
The payload root *is* the rich-text document; there is no title/subtitle.

Example public data:

```json
{
  "html": "<h2>About us</h2><p>We build <strong>things</strong>.</p>"
}
```

Rendering:

- Inject as HTML (it is already sanitized).
- Style with prose CSS.
- Do not expect classes/styles.
- Images use absolute, public URLs; render them directly.

### 6.2 `content_section`

- Version: 1
- Hosts: page, post
- Media paths: `media`
- Public data:

| Field | Type | Notes |
| --- | --- | --- |
| `title` | string or null | max 255 |
| `subtitle` | string or null | max 500 |
| `body` | `{html}` or null | `raw` stripped |
| `media` | `MediaRef` or null | |
| `cta` | `{label, url}` or null | absolute URL |
| `stats` | `AboutStat[]` or null | max 8 |

At least one of `title`, `body`, `media`, `cta` or `stats` is required on
write; `subtitle` alone is not enough.

Example public data:

```json
{
  "title": "Welcome",
  "subtitle": "A general section",
  "body": {"html": "<p>Section body</p>"},
  "media": {
    "id": "uuid",
    "url": "https://media.example.com/2026/11/hero.png",
    "alt_text": "Hero image"
  },
  "cta": {"label": "Learn more", "url": "https://example.com/about"},
  "stats": [
    {"id": "uuid", "value": "10+", "label": "Years"}
  ]
}
```

Rendering:

- Treat as a flexible section/hero; layout is frontend-owned.
- Optional pieces may be `null`; don't render empty wrappers.
- `body.html` is the only HTML besides `rich_text`.
- `media` may be `null`.
- `stats` may be `null` or a list.

### 6.3 `image`

- Version: 1
- Hosts: page, post
- Media paths: `media`
- Public data:

| Field | Type | Notes |
| --- | --- | --- |
| `media` | `MediaRef` or null | the image |
| `caption` | string or null | max 500 |
| `alt` | string or null | max 255 |

Example:

```json
{
  "media": {"id": "uuid", "url": "https://media.example.com/...", "alt_text": "Team photo"},
  "caption": "Our team",
  "alt": null
}
```

Rendering:

- `<figure>` + `<img>` + optional `<figcaption>`.
- Alt fallback: `data.alt` → `media.alt_text` → `""`.
- `media` can be `null`; render a placeholder or nothing.

### 6.4 `gallery`

- Version: 1
- Hosts: page, post
- Media paths: `items[].media`
- Public data:

| Field | Type | Notes |
| --- | --- | --- |
| `items` | `GalleryItem[]` | 1–20 |
| `layout` | `grid` or `carousel` | default `grid` |

Example:

```json
{
  "items": [
    {
      "id": "uuid",
      "media": {"id": "uuid", "url": "https://media.example.com/...", "alt_text": "Lobby"},
      "caption": "Lobby",
      "alt": null
    }
  ],
  "layout": "grid"
}
```

Rendering:

- Grid or carousel; `layout` is a hint.
- Each item's `media` can be `null`.
- Alt fallback: item `alt` → media `alt_text` → caption → `""`.
- Use item `id` as key when present; otherwise index is acceptable for static
  content.
- Carousel: keyboard controls, focus management, `aria-live` if auto-playing.

### 6.5 `video_embed`

- Version: 1
- Hosts: page, post
- Media paths: none
- Public data:

| Field | Type | Notes |
| --- | --- | --- |
| `provider` | `youtube` or `vimeo` | |
| `url` | string | absolute `http(s)`, max 500 |
| `title` | string or null | max 255 |
| `caption` | string or null | max 500 |
| `aspect_ratio` | `16:9`, `4:3`, `1:1`, `9:16` | default `16:9` |

Example:

```json
{
  "provider": "youtube",
  "url": "https://www.youtube.com/watch?v=dQw4w9WgXcQ",
  "title": "Introduction",
  "caption": "A short tour",
  "aspect_ratio": "16:9"
}
```

Rendering:

- Build an embed URL from the video URL; the API does not provide it.
  - YouTube: `https://www.youtube.com/embed/{id}` or
    `https://www.youtube-nocookie.com/embed/{id}`
  - Vimeo: `https://player.vimeo.com/video/{id}`
- Parse defensively; `provider` and URL could theoretically disagree.
- Use an `<iframe>` with `title` and a container matching `aspect_ratio`.
- `title`/`caption` are plain text.
- No autoplay by default.

### 6.6 `quote`

- Version: 1
- Hosts: page, post
- Media paths: none
- Public data:

| Field | Type | Notes |
| --- | --- | --- |
| `quote` | string | 1–5,000; plain text |
| `attribution` | string or null | max 255 |
| `role` | string or null | max 255 |

Example:

```json
{"quote": "We build things.", "attribution": "Jane Doe", "role": "Founder"}
```

Rendering: `<blockquote>` + optional `<cite>`. Preserve line breaks in the
quote if present.

### 6.7 `code`

- Version: 1
- Hosts: page, post
- Media paths: none
- Public data:

| Field | Type | Notes |
| --- | --- | --- |
| `code` | string | 1–20,000; plain text |
| `language` | string or null | max 50 |
| `filename` | string or null | max 255 |

Example:

```json
{"code": "const x = 1;", "language": "ts", "filename": "example.ts"}
```

Rendering:

- `<pre><code>` with the code as text; never inject as HTML.
- Optional syntax highlighting based on `language`.
- Optional filename caption.
- Preserve whitespace and line breaks.

### 6.8 `divider`

- Version: 1
- Hosts: page, post
- Media paths: none
- Public data:

| Field | Type | Notes |
| --- | --- | --- |
| `style` | `line`, `space`, `dots` | default `line` |

Example:

```json
{"style": "line"}
```

Rendering: a visual separator. Use `<hr>` for `line`, vertical spacing for
`space`, and a decorative dots element for `dots`. Mark purely decorative
elements as hidden from assistive technology.

### 6.9 `item_list`

- Version: 1
- Hosts: page, post
- Media paths: `items[].media`
- Public data:

| Field | Type | Notes |
| --- | --- | --- |
| `title` | string or null | max 255 |
| `subtitle` | string or null | max 500 |
| `items` | `ItemListEntry[]` | 1–50 |
| `layout` | `list`, `grid`, `cards` | default `list` |

Each item: `id`, `title`, `subtitle`, `description`, `media`, `url`,
`attributes` (max 10 label/value pairs).

Example:

```json
{
  "title": "Services",
  "subtitle": null,
  "items": [
    {
      "id": "uuid",
      "title": "Consulting",
      "subtitle": "Strategy",
      "description": "We help you plan.",
      "media": {"id": "uuid", "url": "https://media.example.com/...", "alt_text": "Consulting"},
      "url": "https://example.com/consulting",
      "attributes": [
        {"label": "Duration", "value": "2 weeks"}
      ]
    }
  ],
  "layout": "cards"
}
```

Rendering:

- `layout` is a hint: list, grid or cards.
- `media` can be `null`.
- `url` is an absolute link; render the item as a link/card if present.
- `attributes` is a list of label/value rows.
- All text is plain.

### 6.10 `cta`

- Version: 2
- Hosts: page, post
- Media paths: none
- Public data:

| Field | Type | Notes |
| --- | --- | --- |
| `title` | string | required, 1–255 |
| `subtitle` | string or null | max 500 |
| `text` | string or null | max 1,000 |
| `button` | `{label, url}` | required; URL absolute `http(s)` |

Example:

```json
{
  "title": "Ready to start?",
  "subtitle": "Let's talk",
  "text": "Book a call today.",
  "button": {"label": "Contact us", "url": "https://example.com/contact"}
}
```

Rendering: heading + optional text + a link styled as a button. `button.url`
is safe to use directly.

### 6.11 `faq`

- Version: 2
- Hosts: page, post
- Media paths: none
- Public data:

| Field | Type | Notes |
| --- | --- | --- |
| `title` | string or null | max 255 |
| `subtitle` | string or null | max 500 |
| `items` | `FaqItem[]` | 1–50 |

Each item: `id` (UUID), `question` (1–500), `answer` (1–5,000). The collection
key is `items`, not `questions`.

Example:

```json
{
  "title": "FAQ",
  "subtitle": null,
  "items": [
    {
      "id": "uuid",
      "question": "What do you do?",
      "answer": "We build things.\nWe also explain them."
    }
  ]
}
```

Rendering:

- Accordion or disclosure list; use button semantics and `aria-expanded`.
- `answer` is plain text; preserve newlines (`white-space: pre-line` or
  split into paragraphs).
- Do not inject `answer` as HTML.

### 6.12 `testimonials`

- Version: 1
- Hosts: page, post
- Media paths: `testimonials[].media`
- Public data:

| Field | Type | Notes |
| --- | --- | --- |
| `title` | string or null | max 255 |
| `subtitle` | string or null | max 500 |
| `testimonials` | `Testimonial[]` | 1–50 |

Each testimonial: `id`, `quote` (1–5,000), `name` (1–255), `role` (max 255),
`media` (`MediaRef`/null), `rating` (integer 1–5 or null).

Example:

```json
{
  "title": "Testimonials",
  "subtitle": null,
  "testimonials": [
    {
      "id": "uuid",
      "quote": "Great work.",
      "name": "Camila Ruiz",
      "role": "Owner · Café Central",
      "media": {"id": "uuid", "url": "https://media.example.com/...", "alt_text": "Camila"},
      "rating": 5
    }
  ]
}
```

Rendering:

- Cards or carousel.
- `media` can be `null`; render initials/placeholder.
- `rating` is 1–5 or `null`; render stars accessibly (`aria-label`).
- All text is plain.

### 6.13 `pricing`

- Version: 3
- Hosts: page, post
- Media paths: none
- Public data:

| Field | Type | Notes |
| --- | --- | --- |
| `title` | string or null | max 255 |
| `subtitle` | string or null | max 500 |
| `plans` | `PricingPlan[]` | 1–12 |

Each plan:

| Field | Type | Notes |
| --- | --- | --- |
| `id` | UUID or null | usually filled |
| `name` | string | 1–255 |
| `price` | integer, string or null | integer ≥ 0, string 1–100, or null |
| `discount` | integer or null | percentage 1–100; requires numeric price |
| `discount_until` | date string or null | `YYYY-MM-DD`; requires discount |
| `discount_price` | integer or null | derived from `price` and `discount`; do not set manually |
| `period` | string or null | max 100, e.g. "per month" |
| `description` | string or null | max 1,000 |
| `features` | string[] | 0–50; each 1–500 |
| `featured` | boolean | default false; highlighted plan |
| `cta` | `{label, url}` or null | optional |

Price semantics:

- Integer: a numeric amount in whole units. There is **no currency field**;
  choose/display currency per site.
- String: a semantic label such as `"ask"`, `"custom"`, `"variable"` or
  `"A consultar"`.
- `null`: no published price.
- `discount_price` is derived as
  `round_half_up(price × (100 − discount) / 100)` for numeric prices; it is
  `null` for labels, null prices, or no discount.
- `price` is the base/list price; `discount_price` is the effective price.

Example:

```json
{
  "title": "Plans",
  "subtitle": null,
  "plans": [
    {
      "id": "uuid",
      "name": "Starter",
      "price": 150000,
      "discount": null,
      "discount_until": null,
      "discount_price": null,
      "period": "one-time",
      "description": "For a first collaboration.",
      "features": ["1 review", "2 stories"],
      "featured": false,
      "cta": {"label": "Choose", "url": "https://example.com/checkout"}
    }
  ]
}
```

Rendering:

- Highlight `featured`.
- If `discount_price` is non-null, show it as the effective price and
  `price` as the crossed-out base.
- If `price` is a string, render it as a label, not a number.
- `discount_until` is a date, not a timestamp.
- Features are plain strings.
- `cta` may be `null`.

### 6.14 `contact`

- Version: 2
- Hosts: page only
- Media paths: none
- Public data:

| Field | Type | Notes |
| --- | --- | --- |
| `title` | string | required, 1–255 |
| `subtitle` | string or null | max 500 |
| `text` | string or null | max 5,000; plain text |
| `submit_label` | string | required, 1–100 |
| `fields` | `ContactField[]` | 1–20; keys unique |

Each field: `key`, `label`, `type`, `required`, `placeholder`, `options`.

Example:

```json
{
  "title": "Contact us",
  "subtitle": "We reply within two days",
  "text": "Tell us about your project.",
  "submit_label": "Send",
  "fields": [
    {
      "key": "name",
      "label": "Name",
      "type": "text",
      "required": true,
      "placeholder": "Jane Doe",
      "options": null
    },
    {
      "key": "email",
      "label": "Email",
      "type": "email",
      "required": true,
      "placeholder": null,
      "options": null
    },
    {
      "key": "topic",
      "label": "Topic",
      "type": "select",
      "required": false,
      "placeholder": null,
      "options": ["Sales", "Support"]
    },
    {
      "key": "consent",
      "label": "I agree to be contacted",
      "type": "checkbox",
      "required": true,
      "placeholder": null,
      "options": null
    }
  ]
}
```

Rendering and submission:

- Render one input per field, using `key` as the payload key.
- `select` uses `options`; other types have `options: null`.
- `checkbox` is a single boolean.
- Submit to `POST /api/site/forms/{placement_id}/submissions/` with
  `{"data": {...}}`; use the block's `placement_id`, not `id`.
- Required checkbox must be `true`; optional checkbox can be omitted or
  `false`.
- See `references/api-contract.md` for validation and error mapping.
- The form is page-only. Do not render it on a post.

## 7. Type summary

| Type | Version | Hosts | Form | Media paths |
| --- | --- | --- | --- | --- |
| `rich_text` | 1 | page, post | no | — |
| `content_section` | 1 | page, post | no | `media` |
| `image` | 1 | page, post | no | `media` |
| `gallery` | 1 | page, post | no | `items[].media` |
| `video_embed` | 1 | page, post | no | — |
| `quote` | 1 | page, post | no | — |
| `code` | 1 | page, post | no | — |
| `divider` | 1 | page, post | no | — |
| `item_list` | 1 | page, post | no | `items[].media` |
| `cta` | 2 | page, post | no | — |
| `faq` | 2 | page, post | no | — |
| `testimonials` | 1 | page, post | no | `testimonials[].media` |
| `pricing` | 3 | page, post | no | — |
| `contact` | 2 | page only | yes | — |

## 8. Renderer skeleton

A framework-neutral shape:

```ts
import { AnyBlock, isKnownBlock } from "./public-api";

function renderBlock(block: AnyBlock): unknown {
  if (!isKnownBlock(block)) {
    return null; // unknown/new block type
  }
  switch (block.type) {
    case "rich_text":
      return renderRichText(block.data);
    case "content_section":
      return renderContentSection(block.data);
    case "image":
      return renderImage(block.data);
    case "gallery":
      return renderGallery(block.data);
    case "video_embed":
      return renderVideo(block.data);
    case "quote":
      return renderQuote(block.data);
    case "code":
      return renderCode(block.data);
    case "divider":
      return renderDivider(block.data);
    case "item_list":
      return renderItemList(block.data);
    case "cta":
      return renderCta(block.data);
    case "faq":
      return renderFaq(block.data);
    case "testimonials":
      return renderTestimonials(block.data);
    case "pricing":
      return renderPricing(block.data);
    case "contact":
      return renderContact(block.data, block.placement_id);
  }
}
```

`isKnownBlock` narrows `AnyBlock` to the typed `KnownBlock` union, so the
switch narrows `block.data` automatically. Without the guard, cast after
checking `block.type`.

## 9. Renderer checklist

- Switch on `type`; always have a default branch that skips unknown types.
- Treat unknown/newer `type_version` as renderable only when the shape is
  understood; otherwise show a placeholder.
- Only inject `rich_text.data.html` and `content_section.data.body.html` as
  HTML. Use text nodes everywhere else.
- `code.code` is text, not HTML.
- Handle `null` optional fields and `null` media slots.
- Media URLs are absolute and public; render them directly.
- Use `placement_id` as the list key.
- Do not re-sort blocks; the array order is authoritative.
- Preserve absolute `cta`/`item_list` URLs; use `rel="noopener noreferrer"`
  for `_blank`.
- Prefer semantic HTML and accessible controls.
- Do not depend on block `name` or `key` unless the site explicitly
  standardizes them.
- Do not expect `content_html`, `content_raw`, `hero`, `about`, `heading`,
  `subheading`, `highlighted`, `dynamic`, or `questions`; those are removed or
  renamed.
