# Public API Contract

Verified against a live deployment of the content API on 2026-12-03. The live
schema is at `GET /api/schema/`.

## 1. Base URL and site selection

- The API root is `https://<site-domain>/api`.
- The site is selected by the domain you call; there is no site ID, header or
  query parameter.
- Browsers set the domain from the URL and cannot override it. Use a
  same-origin proxy on the site domain, or call the site's API origin directly
  and allow the frontend origin for CORS.
- A shared API hostname only works if it is configured for that site.
- `www.example.com`, `example.com`, staging hosts and preview hosts are
  distinct domains.
- Public endpoints are anonymous. Do not send access tokens, cookies or a CSRF
  token.

## 2. Request conventions

| Convention | Rule |
| --- | --- |
| Method | Public reads use `GET`; the only public write is the contact form `POST` |
| Paths | Always keep the trailing slash |
| Content type | `application/json` |
| Accept | `Accept: application/json` |
| Field naming | `snake_case` |
| IDs | UUID strings |
| Datetimes | ISO 8601, UTC, usually ending in `Z` |
| Dates | `YYYY-MM-DD` for `discount_until` |
| Auth | None |
| CSRF | Not required |
| Cookies | Not used; `credentials: "omit"` is safe |

The API does not use an API-version prefix. Treat the contract as current and
re-check `/api/schema/` if the API changes.

## 3. Common response types

### `MediaRefModel`

```json
{"id": "uuid", "url": "https://media.example.com/...", "alt_text": "Cover"}
```

- `url` is an absolute, public, unsigned URL. Render it as-is.
- `alt_text` may be empty.
- No mime type, width, height or variants are exposed.
- `featured_media`, `site_logo`, `site_icon` and block media paths are
  image-only by contract. Treat them as images.

### `ContentStatus`

```text
"draft" | "publish" | "private"
```

Public responses only contain `"publish"`; treat the field as informational.

### `PublicAuthorModel`

```json
{"name": "Jane Doe"}
```

Only present on posts; `null` when the author has not opted into a public
byline. It never exposes contact details or account IDs.

### `CategoryRefModel` / `TagRefModel`

```json
{"id": "uuid", "name": "News", "slug": "news"}
```

## 4. Pagination

Every list endpoint uses the same envelope:

```json
{
  "count": 42,
  "num_pages": 5,
  "per_page": 10,
  "page": {
    "number": 1,
    "object_list": []
  }
}
```

- `page` is 1-based, minimum 1, default 1.
- `per_page` is 1–100, default 10.
- `count` is the total matching rows.
- `num_pages` is the total page count. An empty list returns `num_pages: 1`.
- A page beyond the last page returns `page.object_list: []`, not `404`.
- There are no `next`/`previous` URLs; compute them from `number` and
  `num_pages`.

### List vs detail visibility

- **Detail and resolver endpoints** (`/content/posts/{slug}/`,
  `/site/pages/{slug}/`, `/site/pages/resolve/`) return `404 not_found` for
  missing, unpublished or unknown content.
- **List endpoints** (`/content/posts/`, `/content/categories/`,
  `/content/tags/`) return `200` and silently omit drafts and private rows.
- An unknown `categories` or `tags` filter value is not an error; the list is
  simply empty. If an archive route must 404 for an unknown taxonomy slug,
  check the slug against the taxonomy list first.

## 5. Errors

All API errors use:

```json
{
  "detail": [
    {
      "msg": "not_found",
      "type": "user_msg",
      "loc": ["parsed_query", "before"]
    }
  ]
}
```

- `msg` is a stable contract code for business errors (`not_found`,
  `tenant_not_found`), an English validation sentence for schema errors, or
  `Too many requests` for throttling.
- `type` is usually `user_msg`, `value_error` or `ratelimit`.
- `loc` identifies the failing component:
  - query parameter: `["parsed_query", "before"]`
  - path parameter: `["parsed_path", "slug"]`
  - JSON body: `["parsed_body", "data", "email"]`
- Multiple validation errors can be returned in one `detail` array.

### Status meanings

| Status | Meaning |
| --- | --- |
| `400` | Request rejected before reaching the endpoint |
| `404` | `tenant_not_found` or `not_found` |
| `406` | `Accept` does not allow JSON |
| `422` | Query/path/body validation failure |
| `429` | Rate limit (form submissions today) |
| `500` | Unhandled server error; often HTML |

- `tenant_not_found`: the domain you called is not configured as a site. This
  is a connection/configuration problem.
- `not_found`: the published content/page/placement does not exist or is
  unpublished.
- Gateway or hosting errors can return HTML. Always guard `response.json()`.

### `429` rate limit

A `429` means the endpoint is temporarily rate-limited. The quota and counter
scope are server-side policy and may change; do not hardcode them. Rely on the
response:

- `Retry-After` — seconds to wait before retrying. This is the only header you
  need.
- Other rate-limit headers, if present, are advisory hints.

Body:

```json
{"detail":[{"msg":"Too many requests","type":"ratelimit"}]}
```

Back off, disable the action, and show a wait message. Do not retry in a tight
loop.

## 6. Endpoints

### 6.1 `GET /api/content/posts/`

List published posts. Summary only; no blocks.

Query parameters:

| Name | Type | Default | Notes |
| --- | --- | --- | --- |
| `page` | integer ≥ 1 | `1` | 1-based |
| `per_page` | integer 1–100 | `10` | |
| `orderby` | `date`, `modified`, `title`, `slug` | `date` | `date` sorts by `published_at` |
| `order` | `asc`, `desc` | `desc` | **Default is `desc` for every `orderby`** |
| `before` | aware datetime | `null` | strict `published_at < before` |
| `after` | aware datetime | `null` | strict `published_at > after` |
| `categories` | string | `null` | comma-separated category slugs |
| `tags` | string | `null` | comma-separated tag slugs |
| `sticky` | boolean | `null` | `true`/`false` |
| `search` | string ≤ 200 | `null` | full-text term; minimum 2 chars |

Semantics:

- Only `status == "publish"` posts. The `status` field is therefore always
  `"publish"` on public reads; it is informational.
- `categories` is OR within the list; `tags` is OR within the list; the two
  filters are ANDed together.
- `before` and `after` must include a timezone; naive datetimes return `422`.
- `search` under 2 characters disables the search filter; any other filters
  still apply.
- Search ranks by relevance first, then applies the requested ordering.
- Unsupported filters such as `status` or `author` are ignored, not rejected.
- Ties are broken by `id` ascending.
- `date` ordering puts `published_at = null` last in both directions.

Response `200`: `Paginated_PostPublicSummaryModel_`.

Each item:

```json
{
  "id": "uuid",
  "slug": "hello-world",
  "title": "Hello world",
  "excerpt": "Manual summary",
  "status": "publish",
  "sticky": false,
  "published_at": "2026-10-30T12:00:00Z",
  "modified_at": "2026-10-30T12:00:00Z",
  "author": {"name": "Jane Doe"},
  "featured_media": {"id": "uuid", "url": "https://media.example.com/...", "alt_text": "Cover"},
  "categories": [{"id": "uuid", "name": "News", "slug": "news"}],
  "tags": [{"id": "uuid", "name": "Guides", "slug": "guides"}]
}
```

- `author`, `featured_media`, `published_at` can be `null`.
- `categories` and `tags` can be empty arrays. Their order within a post is
  not contractual; sort client-side if display order matters.
- `excerpt` can be an empty string.
- `blocks` is absent.

### 6.2 `GET /api/content/posts/{slug}/`

Path: `slug` matches `^[-a-zA-Z0-9_]+$`, max 200 characters.

Response `200`: `PostDetailModel` — the same fields as the summary plus:

```json
{
  "blocks": [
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
  ]
}
```

- Blocks are ordered by placement order (ties by placement id).
- `blocks` is `[]` when the post has no placements.
- Draft, private and unknown slugs return `404 not_found`.
- Post slugs are flat. A slug change has no redirect; the old URL becomes 404.

### 6.3 `GET /api/content/categories/`

List categories. Flat, not nested.

Query parameters:

| Name | Type | Default | Notes |
| --- | --- | --- | --- |
| `page` | integer ≥ 1 | `1` | |
| `per_page` | integer 1–100 | `10` | |
| `orderby` | `name`, `slug`, `count` | `name` | |
| `order` | `asc`, `desc` | `asc` | |

Response `200`: `Paginated_CategoryModel_`.

Each item:

```json
{
  "id": "uuid",
  "name": "News",
  "slug": "news",
  "description": "Latest news",
  "parent": {"id": "uuid", "name": "Blog", "slug": "blog"},
  "count": 12
}
```

- `parent` is a ref or `null`.
- There is no `children` array.
- `count` counts published posts directly attached to the category, not
  descendants.
- All categories are returned, including `count: 0`.
- A page of categories may not include every parent; paginate/collect all
  pages before building a tree.
- There is no category detail endpoint. An unknown `categories` filter on the
  posts list returns `200` with an empty list; fetch this list to distinguish
  an unknown category from a valid empty one.

### 6.4 `GET /api/content/tags/`

Same query parameters and response envelope as categories, with
`orderby: name | slug | count` and default `name asc`.

Each item:

```json
{
  "id": "uuid",
  "name": "Guides",
  "slug": "guides",
  "description": "",
  "count": 3
}
```

- No `parent`.
- `count` counts published posts directly attached.
- There is no tag detail endpoint. An unknown `tags` filter on the posts list
  returns `200` with an empty list; fetch this list to distinguish an unknown
  tag from a valid empty one.

### 6.5 `GET /api/site/pages/resolve/?path=...`

Resolve a public site path to a published page.

Query parameters:

| Name | Type | Default | Notes |
| --- | --- | --- | --- |
| `path` | string ≤ 2000 | `/` | `/`, canonical slug, or alias |

Resolution order for a normalized path:

1. If the path is root (`/`), return the published page with `is_home: true`.
2. Otherwise return the published page whose canonical `slug` equals the path.
3. Otherwise return the published page whose alias equals the path.

Then:

- Canonical slug wins over an alias with the same text.
- Aliases and slugs are case-sensitive.
- The path is percent-decoded once, query/fragment are ignored, repeated and
  leading/trailing separators are normalized.
- Invalid paths simply do not resolve (`404`).
- Only published pages resolve; aliases pointing to unpublished pages return
  `404`.
- No home page at root returns `404`.

Response `200`: `PagePublicModel`:

```json
{
  "id": "uuid",
  "slug": "events",
  "title": "Events",
  "excerpt": "What is happening",
  "status": "publish",
  "is_home": false,
  "canonical_path": "/events",
  "featured_media": null,
  "published_at": "2026-11-21T10:00:00Z",
  "modified_at": "2026-11-21T10:30:00Z",
  "blocks": []
}
```

- Public pages omit `name`, `aliases`, `author` and `created_at`.
- `canonical_path` is `/` for the home page, otherwise `/{slug}`.
- A home page also resolves at its slug path (`/{slug}`, for example `/home`)
  while `canonical_path` stays `/`. Use `canonical_path` for links and
  optionally redirect the slug path to `/`.
- Aliases are served with `200`; `canonical_path` tells you the canonical URL.
- The public response does not list the page's aliases.

#### Alias rules in detail

| Desired public path | Configuration | Canonical path | Alias needed? |
| --- | --- | --- | --- |
| `/events` | page `slug: "events"` | `/events` | No |
| `/company/events` serving the `/events` page | page `slug: "events"`, alias `company/events` | `/events` | Yes |
| `/` | page with `is_home: true` | `/` | No |
| `/old-events` after renaming `old-events` → `events` | automatic | `/events` | Automatic |

- Do **not** add an alias equal to the page's own slug. It is rejected with
  `422 alias_conflicts_with_slug`.
- An alias cannot shadow any other page's canonical slug. If a page later
  claims a slug that an existing alias uses, the alias is removed; canonical
  slugs always win.
- Aliases may be nested; canonical paths may not. Aliases cannot be `/`; the
  home page is controlled by `is_home`.
- Renaming a page adds the retired slug as an alias.
- Assigning an alias currently owned by another page reassigns it.
- If you need nested **canonical** paths, the API currently only supports flat
  canonical paths. Treat that as a platform change request.

### 6.6 `GET /api/site/pages/{slug}/`

Read one published page by **canonical slug only**. Path `slug` matches
`^[-a-zA-Z0-9_]+$`, max 200.

- Does not resolve aliases; use `/pages/resolve/` for routing.
- Returns the same `PagePublicModel`.
- Draft, private, foreign and unknown slugs return `404 not_found`.

### 6.7 `GET /api/site/settings/`

Response `200`: `SiteSettingsPublicModel`.

```json
{
  "title": "My site",
  "description": "",
  "posts_per_page": 10,
  "timezone": "UTC",
  "site_logo": {"id": "uuid", "url": "https://media.example.com/...", "alt_text": "Logo"},
  "site_icon": null
}
```

- If the site never configured settings, defaults are returned (site name,
  `posts_per_page = 10`, `timezone = "UTC"`).
- `posts_per_page` is at least 1 and has no upper bound. The posts list caps
  `per_page` at 100, so clamp the setting before using it as `per_page`.
- The public payload is exactly these six fields.
- `site_logo` and `site_icon` can be `null`.
- `timezone` is an IANA name; API datetimes remain UTC.

### 6.8 `POST /api/site/forms/{placement_id}/submissions/`

Submit an anonymous contact form.

Path: `placement_id` is the `placement_id` of a `contact` block on a published
page. Do **not** use the block `id`.

Request:

```http
POST /api/site/forms/9b8a7c6d-5e4f-4a3b-2c1d-0e9f8a7b6c86/submissions/
Content-Type: application/json

{"data": {"name": "Jane", "email": "jane@example.com", "message": "Hello"}}
```

- The body is exactly `{"data": {...}}`; unknown top-level keys are rejected.
- `data` keys must match the contact block's declared `fields[].key` values.
- Use strings for `text`, `email`, `tel`, `textarea` and `select`.
- Use a boolean for `checkbox`.
- `null` is treated as absent.
- Optional empty strings are treated as absent.
- Required checkboxes must be `true`.
- Select values must exactly match one of `options`.
- Server-side trimming is applied to non-checkbox values.
- Maximum payload is 32 KB after cleaning.
- Per-type maximum lengths: text 500, tel 50, textarea 5000, email 254,
  select 255.

Success `201`:

```json
{"id": "uuid", "created_at": "2026-11-25T12:00:00Z"}
```

Errors:

- `404 not_found`: unknown placement, unpublished page, or non-form block. The
  API deliberately does not reveal which.
- `422` with all field errors:
  ```json
  {
    "detail": [
      {
        "msg": "This field is required.",
        "type": "user_msg",
        "loc": ["parsed_body", "data", "name"]
      }
    ]
  }
  ```
- `422 invalid_form_submission`: the stored contact-block configuration is
  invalid. Treat it as a generic “form unavailable” error, not a field error.
- `429`: the endpoint is rate-limited. Requests that reach it count, including
  validation failures and `404` placement lookups; requests rejected earlier
  (unknown route, malformed placement ID) may not. Honor `Retry-After`; the
  quota and counter scope are server-side policy, not part of the contract.

No email is sent, no data is echoed, and no file upload is supported.

## 7. Search semantics

- Only `GET /api/content/posts/?search=...` searches.
- Matching uses the English language configuration.
- The term is trimmed; fewer than 2 characters disables the search.
- `websearch` syntax is used, so quotes, `or` and `-` have their usual search
  meaning.
- Indexed text: post title, excerpt, and the text declared by block types:
  `rich_text`, `content_section`, `quote`, `item_list`, `faq`, `pricing`,
  `testimonials`, `cta`, plus `video_embed` title/caption.
- Media-only `image`/`gallery`, `code` and `divider` are not indexed.
- Category names, tag names and author names are not indexed.
- Search results are ranked by relevance first, then by the requested
  `orderby`/`order`.
- Pages are not searchable.
- English stemming means non-English content may match imperfectly; do not
  promise language-perfect results.

## 8. CORS and preflight

- Allowed origins are exact `scheme://host[:port]` strings, normalized
  lowercase, without a path or trailing slash.
- A browser origin is allowed only if the site administrator has allowed it.
- Preflight is answered from the request domain, before any content lookup.
- For an allowed origin, preflight returns `200` with:
  - `Access-Control-Allow-Origin: <origin>`
  - `Access-Control-Allow-Credentials: true`
  - `Access-Control-Allow-Methods: DELETE, GET, OPTIONS, PATCH, POST, PUT`
  - `Access-Control-Allow-Headers: accept, authorization, content-type, ...`
  - `Access-Control-Max-Age: 86400`
- For a disallowed origin, preflight still returns `200` but without
  `Access-Control-Allow-Origin`; the browser blocks the request.
- Responses send `Vary: Origin`.
- Cross-origin form submission needs a preflight because of the JSON
  `Content-Type`.
- No credentials are needed; `credentials: "omit"` is safe even though the
  response allows credentials.

## 9. OpenAPI

- `GET /api/schema/` returns the OpenAPI JSON for the API.
- `GET /api/docs/` serves a browsable reference UI.
- The schema may also list non-public operations. Generate a public client only
  from the `/api/content/` and `/api/site/` paths, excluding management
  operations.
- Most public endpoints document `400`, `404`, `406` and `422`; the settings
  endpoint omits `400`, and the form endpoint also documents `429`.

## 10. Quick examples

### Post list

```http
GET /api/content/posts/?page=1&per_page=6&orderby=date&order=desc
Host: site.example.com
Accept: application/json
```

```json
{
  "count": 1,
  "num_pages": 1,
  "per_page": 6,
  "page": {
    "number": 1,
    "object_list": [
      {
        "id": "3f5e8a8e-2f1c-4b8d-9c43-7e4a9f0b1d21",
        "slug": "hello-world",
        "title": "Hello world",
        "excerpt": "A short summary",
        "status": "publish",
        "sticky": false,
        "published_at": "2026-10-30T12:00:00Z",
        "modified_at": "2026-10-30T12:00:00Z",
        "author": {"name": "Jane Doe"},
        "featured_media": null,
        "categories": [],
        "tags": []
      }
    ]
  }
}
```

### Page resolution

```http
GET /api/site/pages/resolve/?path=%2Fcompany%2Fevents
Host: site.example.com
```

```json
{
  "id": "d3919c06-a4d0-4cb9-af08-033f5cb2c9cb",
  "slug": "events",
  "title": "Events",
  "excerpt": "",
  "status": "publish",
  "is_home": false,
  "canonical_path": "/events",
  "featured_media": null,
  "published_at": "2026-11-21T10:00:00Z",
  "modified_at": "2026-11-21T10:30:00Z",
  "blocks": []
}
```

### Form validation

```json
{
  "detail": [
    {
      "msg": "Enter a valid email address.",
      "type": "user_msg",
      "loc": ["parsed_body", "data", "email"]
    }
  ]
}
```
