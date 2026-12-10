# Frontend Integration Guide

This guide covers the connection between a public site frontend and the content
API: domain routing, CORS, media URLs, data fetching, SSR/SEO, caching, forms
and testing.

## 1. Choose a topology

The API selects the site from the domain in the request URL. Browsers set that
domain automatically and cannot override it, so pick a topology that calls the
site through its own domain.

### A. Same-origin proxy (recommended)

```text
Browser → https://site.example.com (frontend)
         → /api/*    proxied to the API
```

- The frontend and API share an origin, so there is no CORS work.
- The site domain reaches the API automatically.
- Media URLs are absolute and load directly; no media proxy is needed.
- The proxy must preserve the original domain; do not rewrite it to a private
  network name.
- In Nginx terms: `proxy_set_header Host $host;`.
- In CDN terms: forward the original host and include it in the cache key.

This is the simplest and most robust production setup.

### B. Cross-origin site API

```text
Browser → https://frontend.example.com
         → https://site.example.com/api/...
```

- The API receives the correct site domain.
- The site must allow your exact frontend origin.
- Media URLs are absolute, so no media proxy is needed.
- Preview deployments with dynamic origins are awkward; use a stable preview
  domain, a tunnel, or a server-side proxy.

### C. Server-side fetch

```text
SSR server → https://site.example.com/api/...   (or a proxy that preserves the site domain)
```

- No CORS, because the request is server-to-server.
- The server must know the site domain from the incoming request or config.
- If you call through a proxy or private network name, it must still present
  the site domain to the API; a proxy that sets the domain explicitly is the
  reliable approach.
- Cache server responses per site.

### D. Per-site API subdomain

```text
Browser → https://api.site.example.com/api/...
```

- This works only if `api.site.example.com` is configured for the site.
- Requires per-site DNS/provisioning; not a good default.
- CORS and media URL handling are the same as topology B.

### Anti-patterns

- `https://api.example.com/api/...` from the browser with a site header or
  query parameter. The API ignores it and uses the domain.
- Assuming `www.example.com` and `example.com` serve the same site. They are
  separate domains unless both are configured; redirect at the edge or allow
  both.
- Using a preview host that is not configured for the site and expecting
  content to load.

## 2. Development and preview environments

Because the site is chosen by domain, a throwaway local origin cannot load a
real site. Options, in order of reliability:

1. **Staging domain.** Ask the site administrator for a configured staging or
   preview domain you can point the dev frontend at.
2. **Public tunnel.** Expose your local frontend through Cloudflare Tunnel,
   ngrok or a platform preview URL, and add that origin to the site's allowed
   origins if you call the API cross-origin.
3. **Same-origin proxy.** Proxy `/api` through your local frontend origin so
   browser requests stay same-origin; the proxy forwards to the site's API.

Practical notes:

- A tunnel or preview origin is a distinct origin. It must be allowed for CORS
  if the browser talks to the API directly.
- `http://` and `https://` versions of the same host are different origins.
- Dynamic preview origins (random per deploy) are poor candidates for
  allow-listing; prefer a stable preview hostname or a server-side proxy.
- Ask the site administrator to confirm which domain(s) are configured before
  debugging content issues.
- Do not edit DNS or server configuration yourself; request the domain and
  origin setup from the site administrator.

## 3. CORS

CORS is browser-only and only matters for cross-origin requests.

- Origins are exact `scheme://host[:port]` values, normalized lowercase,
  without a path or trailing slash.
- `http://example.com` and `https://example.com` are different origins.
- Allowed origins are configured by the site administrator. If you cannot get
  one added, use a same-origin proxy.
- A disallowed origin still gets a `200` preflight response, but without
  `Access-Control-Allow-Origin`; the browser blocks the request. Check the
  browser console/network panel, not just the API logs.
- The API allows `POST`, `GET`, `OPTIONS`, `PATCH`, `PUT`, `DELETE` and the
  usual headers, including `content-type`.
- `Access-Control-Allow-Credentials: true` is set, but public requests do not
  need credentials. `credentials: "omit"` is safe.
- Responses send `Vary: Origin`.
- Dynamic preview origins (for example random Vercel preview URLs) should not
  be registered one by one. Use a stable preview host or a server-side proxy.

## 4. Media URLs

`MediaRef` is:

```json
{"id": "uuid", "url": "https://media.example.com/...", "alt_text": "Cover"}
```

- `url` is an absolute, public, unsigned URL. Render it directly: no base-URL
  joining, signing or proxying.
- The same absolute URLs appear inside rich-text `<img>` markup, so HTML needs
  no post-processing.
- `alt_text` may be empty. Prefer a block-specific `alt`, then `alt_text`, then
  `""` for decorative images.
- There are no image dimensions, variants, `srcset` or thumbnails. Use
  aspect-ratio containers or load dimensions client-side.
- A missing attachment projects as `null`; do not assume the URL exists
  forever. Add an image error fallback.
- Media URLs are public and safe to cache; they are stable and there are no
  signed or expiring URLs. Do not add cache-busting query strings.

## 5. Data fetching per route

A recommended route map:

| Route | Requests |
| --- | --- |
| App layout | `GET /api/site/settings/` |
| `/` | `GET /api/site/pages/resolve/?path=/` |
| Any page path | `GET /api/site/pages/resolve/?path={pathname}` |
| Blog index | `GET /api/content/posts/?page=1&per_page={min(settings.posts_per_page, 100)}&orderby=date&order=desc` |
| Category archive | posts list with `categories={slug}`; fetch categories list for metadata |
| Tag archive | posts list with `tags={slug}`; fetch tags list for metadata |
| Search | posts list with `search={q}`; enforce ≥2 characters in the UI |
| Post detail | `GET /api/content/posts/{slug}/` |
| Contact | find the `contact` block on the current page and submit with its `placement_id` |
| Not found | page/post `404` |

Notes:

- Fetch settings once per layout/request and reuse `posts_per_page` and
  `timezone`.
- Fetch page content through the resolver so aliases work.
- A home page also resolves at its slug; redirect that path to `/` if you want
  a single canonical route.
- Do not fetch post detail for list cards; summaries are enough.
- For a category/tag archive header, fetch the taxonomy list and find the
  matching slug; there is no detail endpoint. Use `per_page=100` and paginate
  if needed. If the slug is absent, return 404; the posts list alone cannot
  distinguish an unknown taxonomy from a valid empty one.
- Build category trees from the flat list and `parent` refs; collect all pages
  first.
- Search pages usually should not be indexed; set `noindex` if appropriate.
- Use `count`, `num_pages`, `page.number` and `per_page` for pagination
  controls. There are no next/previous URLs.
- If a requested page is beyond `num_pages`, redirect to the last page or show
  an empty state.

## 6. SSR, SSG and SEO

The API returns JSON; it does not render final HTML. Use SSR/SSG for SEO and
social previews.

### Metadata sources

| Metadata | Source |
| --- | --- |
| Site title | `settings.title` |
| Site description | `settings.description` |
| Page title | `page.title` |
| Page description | `page.excerpt` or derived text |
| Post title | `post.title` |
| Post description | `post.excerpt` or derived text |
| Canonical (page) | public site origin + `page.canonical_path` |
| Canonical (post) | frontend-defined post route |
| Social image | `featured_media.url`, else first image block media |
| Published date | `published_at` |
| Modified date | `modified_at` |
| Author | `post.author.name` |
| Logo/icon | `settings.site_logo`, `settings.site_icon` |

- `title` and `excerpt` are plain text; escape them for HTML.
- If `excerpt` is empty, derive a summary from the first `rich_text` or
  `content_section.body` HTML, or fall back to the title.
- There are no dedicated meta-title, meta-description, OG or Twitter fields.
- There is no public page list or sitemap endpoint. Build sitemaps from known
  routes or site-provided data. Posts can be enumerated through the paginated
  list; pages and aliases cannot.
- Pages: aliases return `200` with the canonical path. Either set a canonical
  tag or redirect the alias to `canonical_path` for a single URL.
- Posts: slug changes have no redirect. Keep post slugs stable, or maintain
  redirects in the frontend/edge.
- No public preview/draft access.
- No i18n fields. Choose `<html lang>` from the site/frontend configuration.
- `timezone` is for display; datetimes are UTC.
- Rich-text HTML may contain `h1`; check heading hierarchy in context.
- Build structured data (Article, FAQPage, LocalBusiness, etc.) from the
  exposed fields; the API does not send JSON-LD.

### Status codes

- Return HTTP `404` from the frontend when the resolver or post detail returns
  `404 not_found`.
- Do not return `200` with an empty page for unknown content; that hurts SEO.
- Distinguish `tenant_not_found` (wrong or unconfigured domain) from
  `not_found` (missing content); usually both surface as a 404, but log the
  former.

## 7. Caching and revalidation

- Public responses have no `ETag`, `Last-Modified` or cache headers.
- Responses send `Vary: Origin`; any shared cache must vary by `Origin` and by
  the site domain.
- Never cache one site's response for another site.
- Use application-level caching:
  - Short TTL for settings/layout data.
  - Page/post data can be cached longer if you can revalidate after content
    changes.
  - `modified_at` is a useful version key.
- There is no webhook or publish event. Rebuild/revalidate on a schedule, on
  deploy, or when the site's content workflow triggers it.
- If using a CDN:
  - Preserve and key on the site domain.
  - Do not strip the domain at the edge.
  - Purge by site/domain when content changes.
  - Do not cache `POST` form submissions.
- Service workers: avoid indefinitely stale content unless the product wants
  offline behavior; there is no push-based invalidation.

## 8. Contact-form integration

1. Find `block.type === "contact"` on a published page.
2. Render fields from `block.data.fields`.
3. Submit:

```ts
await fetch(`${apiBase}/site/forms/${block.placement_id}/submissions/`, {
  method: "POST",
  headers: { "content-type": "application/json", accept: "application/json" },
  credentials: "omit",
  body: JSON.stringify({ data: values }),
});
```

4. Use `placement_id`, not `block.id`.
5. Map `422` errors:

```ts
type ErrorDetail = { msg: string; type?: string; loc?: (string | number)[] };

function fieldErrors(detail: ErrorDetail[]): Record<string, string[]> {
  const out: Record<string, string[]> = {};
  for (const item of detail) {
    if (item.loc?.[0] === "parsed_body" && item.loc[1] === "data") {
      const key = String(item.loc[2]);
      (out[key] ??= []).push(item.msg);
    }
  }
  return out;
}
```

6. Handle:
   - `201`: show confirmation; the receipt has only `id` and `created_at`.
   - `404`: generic “form unavailable”; the page/placement may have been
     unpublished or removed.
   - `422`: field-level errors; show all.
   - `429`: read `Retry-After`; disable submit and show a wait message. Do not
     auto-retry in a loop.
   - Network/CORS error: show a generic retry message; check the origin config.
7. Do not send extra fields; unknown keys are rejected. A client-side honeypot
   only works if it is not submitted.
8. No file uploads, multi-select, captcha or email notification.

## 9. Framework notes

These are short integration notes, not full implementations.

### Next.js App Router

- Fetch in Server Components; use `cache: "no-store"` or `next.revalidate`.
- Use a catch-all route or `[slug]` and call the resolver with
  `params`/`pathname`; do not assume the path equals a slug.
- `generateMetadata` can read `page.title`, `page.excerpt`,
  `page.canonical_path`, `post.featured_media`, `post.published_at`.
- Call `notFound()` on API `404`.
- `next/image` needs `remotePatterns` for the media host; media URLs are
  already absolute, so no loader or normalization is needed.
- If using rewrites, verify the API still sees the site domain. If the rewrite
  changes it, use a custom proxy/server that forwards the original domain.
- Cache per site domain; do not share a cache entry across domains.

### Astro

- Fetch in page frontmatter for SSG/SSR.
- Use `Astro.url.pathname` for the resolver.
- Set `Astro.response.status = 404` when the resolver returns `404`.
- Media URLs are absolute; render them directly.
- Use `Astro.props` to pass page/post data into block components.
- For static builds, `getStaticPaths` needs a known route list; the public API
  does not enumerate pages.

### Nuxt

- Use `useFetch`/`$fetch` with a runtime API base URL.
- Use `useRoute().path` for the resolver.
- Handle `404` with `createError({ statusCode: 404 })`.
- Media URLs are absolute; render them directly.
- Cache per site domain; SSR requests must carry the site domain.

### SvelteKit

- Load data in `+page.server.ts`/`+layout.server.ts`.
- Use `event.url.pathname` for the resolver.
- Throw `error(404, ...)` on `404`.
- Media URLs are absolute; render them directly.
- Cache per site domain; do not share load results across sites.

### Any framework

- Keep one API client with a configurable `baseUrl`.
- Derive the site domain from the incoming request in SSR; do not hardcode a
  single site if the deployment serves several domains.
- If the deployment serves one site, set `API_BASE_URL` at build/deploy time.
- Separate `ApiError` (HTTP/JSON) from network/CORS errors.
- Guard JSON parsing for HTML error responses.

## 10. Testing checklist

- All endpoints return the expected shapes and status codes.
- Page resolver: root, canonical slug, nested alias, unknown path, missing
  home, unpublished page.
- Alias canonicalization: alias returns the page with the canonical
  `canonical_path`.
- Post list: pagination, out-of-range page, ordering defaults, category/tag
  filters, date filters, search minimum length.
- Post detail: blocks, empty blocks, 404 for draft/private/unknown.
- Block renderer: all 14 types, unknown type, newer `type_version`, null
  optional fields, null media, relative/absolute media.
- Rich text: HTML rendering, no `raw`, no class/style assumptions, relative
  image rewrite/proxy.
- Code block: HTML is not interpreted.
- Contact form: required fields, email/select/checkbox validation, unknown
  field rejection, 404, 429, success receipt, error mapping.
- `tenant_not_found` vs `not_found` handling.
- Non-JSON error guard.
- CORS preflight in a deployed preview or tunnel.
- SSR 404 status and canonical tags.
- Cache isolation between sites (domain in the cache key).

## 11. Deployment checklist

- The site domain is configured and active.
- The frontend origin is allowed if cross-origin.
- The API base URL points at the site domain.
- The proxy forwards the original domain and `/api`.
- Media URLs are absolute and public; no media proxy is required.
- CDN/cache keys include the site domain and vary by `Origin`.
- No access token, cookie or secret is shipped to the public client.
- Content revalidation process is defined; there are no webhooks.
- Staging/preview domains are configured or proxied.
- HTTPS is used end-to-end; mixed content is avoided.
- `GET /health` is monitored; `GET /api/schema/` is used for contract checks.
