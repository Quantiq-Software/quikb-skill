# Public API Limitations and Workarounds

The public API is intentionally small. When a design asks for something below,
do not invent an endpoint. Use the workaround or raise it as a product
decision.

## 1. Content discovery

| Missing | Consequence | Workaround |
| --- | --- | --- |
| Public page list | You cannot enumerate all pages or aliases for a sitemap | Build the sitemap from known routes, a build-time export, or site-provided data |
| Category/tag detail endpoint | No direct metadata lookup | Fetch the paginated list and find the slug |
| Author pages / author filter | No author archive or author-specific feed | Show the byline only; author data beyond the name is not public |
| Page search | Search only covers posts | Build a separate page index at build time, or use a third-party search service |
| Sitemap/robots endpoint | No generated sitemap | Generate in the frontend/build pipeline |
| Related/popular posts | No recommendations endpoint | Fetch recent posts and filter client-side by category/tag; no popularity data |
| View counts / analytics | No counters | Use frontend analytics; do not invent a count endpoint |

## 2. Page routing and aliases

| Missing | Consequence | Workaround |
| --- | --- | --- |
| Nested canonical page paths | Canonical paths are flat (`/{slug}`) | Use flat canonical routes; nested paths can only be aliases |
| Public alias list | You cannot enumerate aliases | Route every pathname through the resolver; use `canonical_path` for links |
| Alias-to-canonical redirects | Aliases return `200` | Optionally 301 redirect to `canonical_path` or set a canonical tag |
| Post redirects | Post slug changes 404 | Keep slugs stable, or maintain redirects in the frontend or at the edge |
| Page hierarchy | Pages are flat | Use aliases or frontend route conventions |

## 3. Content and rendering

| Missing | Consequence | Workaround |
| --- | --- | --- |
| Pre-rendered HTML | No ready-made page HTML | SSR/SSG the frontend and render blocks |
| SEO/meta/OG fields | No dedicated meta title/description/image | Use `title`, `excerpt`, `featured_media`; derive fallbacks |
| Image variants/dimensions | No thumbnails, `srcset`, width/height | Use original URLs, aspect-ratio containers, CDN transforms |
| Image mime type in `MediaRef` | Cannot branch on image type | Assume images; media paths are validated as images |
| i18n fields | One content value per field | One locale per site, or separate sites |
| Nested block containers | No columns/containers | Compose at the frontend level from the flat ordered block list |
| Dynamic listing block | No “latest posts” block inside a page | Render a feed separately on the page |
| Custom taxonomies | Only categories and tags | Use categories/tags or frontend data |
| Comments/reactions | No social features | Integrate a third-party service |
| Page/post revisions | No public history | Not available publicly |
| Public preview/draft access | You cannot preview unpublished content | Ask the site administrator to publish, or preview from their content tooling |
| Scheduled publishing | Future `published_at` is rejected | Publish manually; no scheduling |
| `default_category` public | Home feed cannot know the site default | Use all posts or a frontend-configured category |
| Contact/social settings | No public email/phone/social links | Put them in content or a frontend config |

## 4. Caching and events

| Missing | Consequence | Workaround |
| --- | --- | --- |
| `ETag` / `Last-Modified` | No conditional requests or cheap revalidation | Use application-level caching and `modified_at` |
| Cache headers | No shared-cache policy from the API | Set cache policy at the frontend/CDN, keyed by the site domain |
| Webhooks / publish events | No push invalidation | Rebuild/revalidate on a schedule or from the site's content workflow |
| Public cache purge API | No API trigger | Purge the frontend/CDN cache yourself |

## 5. Forms

| Missing | Consequence | Workaround |
| --- | --- | --- |
| Forms other than `contact` | Only contact blocks submit | Use a `contact` block |
| File uploads | No attachments in submissions | Use a third-party upload flow |
| Multi-select / radio groups | Only text/email/tel/textarea/select/checkbox | Use `select` for single choice; checkbox for booleans |
| Captcha / anti-spam | No captcha; submissions are rate-limited | Add frontend UX protections; do not send extra fields |
| Email notifications | No email is sent on submit | Integrate an external notification service |
| Submission status API | No public read of submissions | Site administrators read submissions in their content tooling |
| Field schema snapshot | Historical submissions keep raw key/value data | Do not assume labels/types are available when reading submissions |

## 6. Domains and connection

| Missing | Consequence | Workaround |
| --- | --- | --- |
| Site ID/slug in public responses | Frontend cannot identify the site from JSON | Use the request domain and site settings |
| Site manifest endpoint | No public config beyond settings | Use `/api/site/settings/` plus frontend config |
| Public domain list | No API to discover configured domains | Configure the public site origin in the frontend |
| Wildcard domains | Each domain must be configured for the site | Ask the site administrator to add `www`, apex, staging and preview domains, or proxy |
| Public CORS wildcard | Origins must be allowed explicitly | Use a same-origin proxy or request the exact origin |

## 7. Features that need a platform change

If any of these become hard requirements, raise them with the API provider
rather than working around them:

- Nested **canonical** page paths (for example `/company/events` as canonical).
- A public page/alias list or generated sitemap.
- A public category/tag detail endpoint.
- Public author profiles or author archives.
- Page search or global search across pages and posts.
- SEO/meta/OG fields separate from content fields.
- Public `default_category` or a site manifest.
- Image variants/dimensions or a media library API.
- Draft preview for the public site.
- Scheduled publishing.
- Post redirects after slug changes.
- Public cache invalidation/webhooks.
- Form file uploads, captcha, or email notifications.
- i18n/multi-locale content.
- Nested block containers or dynamic listing blocks.

## 8. Questions to ask the site administrator

Before building features that depend on site configuration, ask:

1. What is the canonical public site domain? Are `www` and apex both live?
2. Is the frontend same-origin with the API, or cross-origin? If cross-origin,
   which exact origin should be allowed?
3. Which page paths are canonical vs aliases?
4. Is there a default category for the home feed?
5. What currency/locale should pricing use?
6. Are there social/contact links that are not in content?
7. How is content published, and how should the frontend revalidate?
8. Are staging/preview hosts separate configured domains?
9. Are there image CDN/transform requirements?

## 9. What not to do

- Do not call non-public or management endpoints from the public frontend.
- Do not send a site ID, site slug or custom site header.
- Do not assume a shared API host serves the site.
- Do not assume the URL path equals the page slug; always use the resolver.
- Do not expect a page list, sitemap or preview endpoint.
- Do not expect pre-rendered HTML.
- Do not inject plain-text fields as HTML.
- Do not use `block.id` as the form target; use `placement_id`.
- Do not cache one site's response for another site.
- Do not rely on ETag/conditional requests or webhooks.
