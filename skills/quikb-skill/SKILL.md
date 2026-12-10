---
name: quikb-skill
description: Build or modify a public website that consumes this anonymous content and site-builder API. Use for page routing, posts, categories/tags, site settings, block rendering, search, pagination, media URLs, CORS/domain setup, and contact forms.
metadata:
  version: "1.0.1"
  verified: "2026-12-03"
---

# Public Site Frontend

This skill is for AI agents building the **public-facing website of one site**,
or a frontend that serves several sites, against this content API. The API is a
headless CMS: it returns structured content, and the frontend owns routing,
layout, rendering, SEO and caching.

## Scope

In scope:

- Page routing and page rendering
- Posts, categories, tags, search and pagination
- Site settings
- Block rendering
- Contact-form submissions
- Domain, CORS and media-URL integration

Out of scope:

- Non-public management endpoints
- Authentication, member accounts and tokens
- API or hosting changes

Use only the public endpoints listed here.

## Mental model

- **One site = one domain.** The site is selected by the domain you call.
  There is no site ID, header or query parameter to send.
- Public reads are **anonymous**. Do not send access tokens, cookies or CSRF
  tokens.
- Public endpoints expose only published content. **Detail and resolver
  endpoints** return `404 not_found` for missing or unpublished content.
  **List endpoints** return `200` and silently omit non-published rows; an
  unknown filter value yields an empty list.
- Pages and posts are **ordered lists of blocks**, not HTML documents. Map
  `block.type` to a component and render `block.data`.
- The API never renders the final page. SSR/SSG the frontend if SEO matters.
- Content is scoped to the site you call; you cannot request another site's
  content.

## Before writing code: connection checklist

1. **Pick the API origin.**
   - `API_BASE_URL` is the site origin plus `/api`, for example
     `https://site.example.com/api`.
   - The site is selected by the domain you call. Browsers set that domain from
     the URL and cannot override it, so the API must be reached through the
     site's own domain.
   - Recommended topology: serve the frontend on the site domain and proxy
     `/api/*` to the API. This makes requests same-origin.
   - If the frontend is on another origin, call the site's API origin directly
     and ask the site administrator to allow your frontend origin for CORS.
   - A shared `api.example.com` will not identify the site unless that host is
     registered for it. Do not invent a site header or site ID.
   - `www.example.com` and `example.com` are different sites unless both are
     configured. Staging and preview hosts are separate too.

2. **Keep the trailing slash.**
   - `/api/content/posts/` works.
   - `/api/content/posts` redirects (GET) or can fail (POST).
   - Always use the exact paths below.

3. **Send `Accept: application/json`.**
   - The API only serializes JSON; a different `Accept` returns `406`.

4. **Allow CORS only when needed.**
   - Same-origin proxy: no CORS work.
   - Cross-origin: the site must allow your exact origin
     (`scheme://host[:port]`, no path, no trailing slash). Ask the site
     administrator; you cannot enable it from the frontend.
   - The browser sends a preflight for JSON `POST`; a disallowed origin gets a
     response without `Access-Control-Allow-Origin`, and the browser blocks the
     request.

5. **Local development and preview environments.**
   - The site is selected by domain, so a throwaway `localhost` origin cannot
     load a real site.
   - Point your dev or preview deployment at the site's URL with a public
     tunnel (for example Cloudflare Tunnel, ngrok or a platform preview domain),
     or use a dedicated staging domain the site administrator has configured.
   - Any tunnel or preview origin is a different origin: add it to the allowed
     origins for the site, or proxy `/api` through your own frontend origin so
     requests stay same-origin.
   - Staging and preview domains are separate from the public site; do not
     assume content or configuration is identical.

6. **Useful discovery endpoints.**
   - OpenAPI JSON: `GET /api/schema/`
   - API reference UI: `GET /api/docs/`
   - Health: `GET /health`

## Public API surface

| Method | Path | Returns |
| --- | --- | --- |
| GET | `/api/content/posts/` | Paginated post summaries (no blocks) |
| GET | `/api/content/posts/{slug}/` | One published post with ordered blocks |
| GET | `/api/content/categories/` | Paginated categories with published-post counts |
| GET | `/api/content/tags/` | Paginated tags with published-post counts |
| GET | `/api/site/pages/resolve/?path=...` | One published page by root path, slug or alias |
| GET | `/api/site/pages/{slug}/` | One published page by slug |
| GET | `/api/site/settings/` | Public site settings |
| POST | `/api/site/forms/{placement_id}/submissions/` | Contact-form receipt |

Read `references/api-contract.md` before writing fetch code. It contains every
query parameter, default, response field, error shape and example.

Minimal client (copy `assets/public-api.ts` into the project):

```ts
import {
  createPublicApi,
  feedPageSize,
} from "./public-api";

const api = createPublicApi({ baseUrl: `${location.origin}/api` });
const settings = await api.getSettings();
const page = await api.resolvePage(location.pathname);
const posts = await api.listPosts({
  per_page: feedPageSize(settings),
  orderby: "date",
  order: "desc",
});
```

If the API is on another origin, use its URL including `/api` and ask the site
administrator to allow your origin for CORS. Media URLs are absolute, so they
need no extra setup.

## Page routing and aliases — read this carefully

Pages are routed through the resolver, not by assuming the URL equals a slug.

- A page's **canonical path** is `/` when `is_home` is true, otherwise
  `/{slug}`. The `slug` is the primary public path.
- A home page (`is_home: true`) resolves at `/` and also at `/{slug}` (for
  example `/home`); `canonical_path` remains `/`. Use `canonical_path` for
  links, and optionally redirect the slug path to `/` to avoid duplicate
  routes.
- A page with `slug: "events"` is served at `/events` with **no alias**.
  Adding an alias `events` to that same page is invalid: aliases cannot equal
  any page's canonical slug (`422 alias_conflicts_with_slug`).
- `aliases` are **additional** public paths that serve the same page with
  `200`. They may be nested. Example: page `slug: "events"` with alias
  `"company/events"` serves both `/events` and `/company/events`;
  `canonical_path` stays `/events`.
- `resolve?path=...` checks canonical slugs first, then aliases. A canonical
  slug always wins over an alias.
- Renaming a page automatically adds the old slug as an alias, so old URLs
  keep working.
- Canonical page paths are flat. A nested path can only be an alias, not a
  canonical path. Do not design nested **canonical** routes unless the API
  changes.
- The public page response exposes `canonical_path` but not the alias list.
  Use `canonical_path` for links, canonical tags and sitemaps.
- Aliases are served with `200`; if you want one canonical URL, redirect
  aliases to `canonical_path` or set the canonical tag.
- Paths are case-sensitive and normalized once (percent-decoded, no repeated
  separators, query/fragment ignored). Pass `location.pathname`.
- If no published page resolves, return your site's 404. A missing home page
  also makes `/` return `404`.

Recommended routing:

```text
GET /api/site/pages/resolve/?path=/
GET /api/site/pages/resolve/?path=/events
GET /api/site/pages/resolve/?path=/company/events
```

Use `/api/site/pages/{slug}/` only when you already know the canonical slug
(for example, from a build-time route table or a known canonical link).

## Posts and archives

- `GET /api/content/posts/` returns summaries: `id`, `slug`, `title`,
  `excerpt`, `status`, `sticky`, `published_at`, `modified_at`, `author`,
  `featured_media`, `categories`, `tags`. **No blocks.**
- `GET /api/content/posts/{slug}/` adds ordered `blocks`.
- `status` is always `"publish"` on public reads; it is informational.
- Public `author` is `{name}` when the author opted into a public byline,
  otherwise `null`. It never exposes contact details or account IDs.
- Filters: `page`, `per_page`, `orderby`, `order`, `before`, `after`,
  `categories`, `tags`, `sticky`, `search`.
- `categories` and `tags` are comma-separated slugs. They are OR within each
  list and AND across the two filters.
- `before`/`after` compare strictly against `published_at` and require
  timezone-aware ISO datetimes.
- `order` defaults to `desc` even when `orderby=title`. Always send `order`
  explicitly.
- Search uses English full-text matching (websearch syntax) with a minimum of
  2 characters. Shorter terms disable the search filter; other filters still
  apply. Search ranks first, then applies the chosen ordering. Only posts are
  searchable, and English stemming means non-English content may match
  imperfectly.
- Categories and tags are flat paginated lists. Categories have a `parent`
  ref but no children array; `count` is the number of published posts directly
  attached.
- A list request with an unknown category/tag slug returns `200` with an empty
  list. If you need to distinguish an unknown archive from a valid empty one,
  check the slug against the taxonomy list endpoint first.
- There is no public category/tag detail endpoint and no public author filter
  or author page.

## Blocks

Every page and post body is an ordered array of blocks:

```json
{
  "id": "block-uuid",
  "placement_id": "placement-uuid",
  "key": "home-hero",
  "name": "Home hero",
  "type": "content_section",
  "type_version": 1,
  "order": 0,
  "data": {}
}
```

Rules:

- Render in array order. `order` may have gaps; do not re-sort.
- Use `placement_id` as the render key. `id` identifies a block definition and
  can be shared across pages; `key` is an optional site-defined stable
  identifier; `name` is a public label, not content.
- Public reads strip the editor document (`raw`) and resolve declared media
  references to `{id, url, alt_text}` or `null`.
- **Only `rich_text.html` and `content_section.body.html` are HTML.** All other
  strings are plain text. `code.code` is plain text and must be escaped.
- Rich-text HTML is sanitized before delivery. It has no `class` or `style`
  attributes; style it with prose CSS.
- Media references resolve to absolute, public URLs; render them directly.
- Unknown block types must be skipped or shown as a placeholder. Unknown/newer
  `type_version` values must not crash the renderer.
- `contact` is page-only and is the only form block currently supported.

Current catalog (14 types):

| Type | Version | Hosts |
| --- | --- | --- |
| `rich_text` | 1 | page, post |
| `content_section` | 1 | page, post |
| `image` | 1 | page, post |
| `gallery` | 1 | page, post |
| `video_embed` | 1 | page, post |
| `quote` | 1 | page, post |
| `code` | 1 | page, post |
| `divider` | 1 | page, post |
| `item_list` | 1 | page, post |
| `cta` | 2 | page, post |
| `faq` | 2 | page, post |
| `testimonials` | 1 | page, post |
| `pricing` | 3 | page, post |
| `contact` | 2 | page only |

Read `references/blocks.md` for every field, limit, example and rendering note.
Use `assets/block-schemas.json` for content-shape validation or code
generation. It describes the authored shape: public reads strip `raw` and
replace media references with `MediaRef` objects, so use the TypeScript types
in `assets/public-api.ts` for public payloads.

## Site settings

`GET /api/site/settings/` returns:

```json
{
  "title": "Site title",
  "description": "Tagline",
  "posts_per_page": 10,
  "timezone": "UTC",
  "site_logo": {"id": "...", "url": "...", "alt_text": "..."},
  "site_icon": null
}
```

- Use `posts_per_page` as the default feed size, but clamp it to 100: the list
  endpoint rejects `per_page > 100`.
- Use `timezone` for display; API datetimes are UTC.
- `site_logo` and `site_icon` can be `null`.
- The public settings are exactly these six fields; do not expect a default
  category or other site configuration here.

## Contact forms

1. Find the `contact` block in the page's `blocks`.
2. Render inputs from `block.data.fields`.
3. Submit to:
   ```http
   POST /api/site/forms/{block.placement_id}/submissions/
   Content-Type: application/json

   {"data": {"field_key": "value"}}
   ```
4. Use `placement_id`, not `block.id`.
5. The placement's page must be published; otherwise `404 not_found`.
6. Field types: `text`, `email`, `tel`, `textarea`, `select`, `checkbox`.
7. Validation errors come back as `422` with
   `loc: ["parsed_body", "data", field_key]`; map them to the form fields.
8. A `422 invalid_form_submission` means the stored block configuration is
   broken; show a generic “form unavailable” error.
9. Success is `201 {"id": "...", "created_at": "..."}`. No email is sent.
10. The endpoint is rate-limited. On `429`, honor `Retry-After`, disable the
    submit button and show a wait message; do not auto-retry in a loop.
11. No auth, CSRF, captcha, file uploads, multi-select/radio groups or email
    notifications.

## Pagination and errors

Pagination:

```json
{"count": 42, "num_pages": 5, "per_page": 10,
 "page": {"number": 1, "object_list": []}}
```

- `page` is 1-based; `per_page` is 1–100 (default 10).
- Out-of-range pages return an empty `object_list`, not `404`.
- There are no `next`/`previous` links; compute them from `page` and
  `num_pages`.

Errors:

```json
{"detail":[{"msg":"not_found","type":"user_msg"}]}
```

- `tenant_not_found` (404): the domain you called is not configured as a site.
  This is a connection/configuration problem, not missing content.
- `not_found` (404): missing or unpublished content.
- `422`: invalid query/path/body. Validation details have `loc`.
- `429`: rate limit. Only form submissions are rate-limited today. Honor
  `Retry-After` and back off; the exact quota is server-side policy.
- Some gateway or hosting errors can return HTML instead of JSON. Guard JSON
  parsing rather than assuming every response is JSON.
- No ETag/`Last-Modified`; responses do send `Vary: Origin`. Cache keys must
  include the site domain.

## Media

- `MediaRef` is `{id, url, alt_text}`; there is no mime type, width or height.
- `url` is an absolute, public, unsigned URL. Render it directly; no signing,
  proxying or base-URL joining is needed.
- URLs are stable and safe to cache; do not append cache-busting query strings.
- Rich-text HTML may embed `<img src="...">` with the same absolute URLs, so
  images render without post-processing.
- A media slot can be `null` if the attachment is missing. Render a placeholder
  or skip it.
- Alt fallback: block-specific `alt` → `media.alt_text` → `""` (decorative).
- No image variants or dimensions are provided; use aspect-ratio containers or
  load dimensions.

## SEO and caching

- SSR/SSG is recommended; the API does not render HTML.
- Use `title`, `excerpt`, `featured_media`, `published_at`, `modified_at` and
  `canonical_path` for metadata.
- There are no dedicated SEO/meta/OG fields. Fall back to `excerpt`, then
  derive text from the first rich-text/section body.
- For pages, canonical URL = public site origin + `canonical_path`.
- For posts, the frontend defines the route; keep it stable. Post slug changes
  have no redirects.
- No public page list or sitemap endpoint. Build sitemaps from known routes or
  site-provided data; posts can be enumerated via the paginated list.
- No public preview/draft endpoint.
- No ETag, webhooks or revalidation signal. Rebuild/revalidate after content
  changes.
- `modified_at` can be used as an application-level version key.
- No public page search; only post search exists.

## Do not invent

The public API does **not** provide: page list, category/tag detail, author
pages, page search, comments, reactions, newsletter, contact/social settings,
public default category, SEO meta fields, image variants/dimensions,
related posts, popular posts, view counts, sitemap/robots, post redirects,
scheduled publishing, draft preview, page/post revisions, i18n fields, custom
taxonomies, nested block containers, dynamic listing blocks, pre-rendered HTML,
public ETag/cache or webhooks.

See `references/limitations.md` for the workaround or product decision for each.

## Reference map

Read these only when the task needs them:

- `references/api-contract.md` — exact endpoints, params, schemas, errors,
  examples. Read before writing fetch/client code.
- `references/blocks.md` — full public block contract, all 14 types, examples,
  rendering rules. Read before writing block components.
- `references/integration.md` — domain, CORS and media topologies, SSR/SEO,
  caching, forms, framework notes, testing. Read before wiring the app.
- `references/limitations.md` — unsupported features and workarounds. Read
  before proposing product features.
- `assets/public-api.ts` — dependency-free TypeScript client and helpers.
- `assets/block-schemas.json` — authored-shape JSON Schemas for the 14 current
  block types. Public reads strip `raw` and resolve media; use the TypeScript
  types for public payloads.

## Verification

This skill was verified against a live deployment of the content API on
2026-12-03, including `GET /api/schema/` and a configured test site.

If the API changes, re-check `/api/schema/`, the block type versions, and the
public response examples before trusting this snapshot.
