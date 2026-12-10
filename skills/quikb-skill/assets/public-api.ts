/**
 * Dependency-free TypeScript client for the public site API.
 *
 * The base URL must be the API root including `/api`, for example:
 *   https://site.example.com/api
 *
 * The site is selected by the domain in the request URL. Browsers set that
 * domain automatically and cannot override it, so use a same-origin proxy or
 * the site's API origin. For server-side requests that must target a specific
 * site domain, pass a custom `fetch`.
 */

export type UUID = string;
export type ISODateTime = string;
export type ISODate = string;
export type ContentStatus = "draft" | "publish" | "private";

export interface MediaRef {
  id: UUID;
  url: string;
  alt_text: string;
}

export interface PublicAuthor {
  name: string;
}

export interface CategoryRef {
  id: UUID;
  name: string;
  slug: string;
}

export type TagRef = CategoryRef;

export interface Category extends CategoryRef {
  description: string;
  parent: CategoryRef | null;
  count: number;
}

export interface Tag extends CategoryRef {
  description: string;
  count: number;
}

export interface PageEnvelope<T> {
  number: number;
  object_list: T[];
}

export interface Paginated<T> {
  count: number;
  num_pages: number;
  per_page: number;
  page: PageEnvelope<T>;
}

export interface PostSummary {
  id: UUID;
  slug: string;
  title: string;
  excerpt: string;
  status: ContentStatus;
  sticky: boolean;
  published_at: ISODateTime | null;
  modified_at: ISODateTime;
  featured_media: MediaRef | null;
  categories: CategoryRef[];
  tags: TagRef[];
  author: PublicAuthor | null;
}

export interface PostDetail extends PostSummary {
  blocks: AnyBlock[];
}

export interface Page {
  id: UUID;
  slug: string;
  title: string;
  excerpt: string;
  status: ContentStatus;
  is_home: boolean;
  canonical_path: string;
  featured_media: MediaRef | null;
  published_at: ISODateTime | null;
  modified_at: ISODateTime;
  blocks: AnyBlock[];
}

export interface SiteSettings {
  title: string;
  description: string;
  posts_per_page: number;
  timezone: string;
  site_logo: MediaRef | null;
  site_icon: MediaRef | null;
}

export interface FormReceipt {
  id: UUID;
  created_at: ISODateTime;
}

/* ------------------------------------------------------------------ */
/* Blocks                                                             */
/* ------------------------------------------------------------------ */

export interface RichTextData {
  html: string;
}

export interface CtaLink {
  label: string;
  url: string;
}

export interface SectionHeader {
  title: string | null;
  subtitle: string | null;
}

export interface AboutStat {
  id: UUID | null;
  value: string;
  label: string;
}

export interface ContentSectionData extends SectionHeader {
  body: RichTextData | null;
  media: MediaRef | null;
  cta: CtaLink | null;
  stats: AboutStat[] | null;
}

export interface ImageData {
  media: MediaRef | null;
  caption: string | null;
  alt: string | null;
}

export interface GalleryItem {
  id: UUID | null;
  media: MediaRef | null;
  caption: string | null;
  alt: string | null;
}

export interface GalleryData {
  items: GalleryItem[];
  layout: "grid" | "carousel";
}

export interface VideoEmbedData {
  provider: "youtube" | "vimeo";
  url: string;
  title: string | null;
  caption: string | null;
  aspect_ratio: "16:9" | "4:3" | "1:1" | "9:16";
}

export interface QuoteData {
  quote: string;
  attribution: string | null;
  role: string | null;
}

export interface CodeData {
  code: string;
  language: string | null;
  filename: string | null;
}

export interface DividerData {
  style: "line" | "space" | "dots";
}

export interface AttributePair {
  label: string;
  value: string;
}

export interface ItemListEntry {
  id: UUID | null;
  title: string;
  subtitle: string | null;
  description: string | null;
  media: MediaRef | null;
  url: string | null;
  attributes: AttributePair[];
}

export interface ItemListData extends SectionHeader {
  items: ItemListEntry[];
  layout: "list" | "grid" | "cards";
}

export interface CtaData {
  title: string;
  subtitle: string | null;
  text: string | null;
  button: CtaLink;
}

export interface FaqItem {
  id: UUID | null;
  question: string;
  answer: string;
}

export interface FaqData extends SectionHeader {
  items: FaqItem[];
}

export interface Testimonial {
  id: UUID | null;
  quote: string;
  name: string;
  role: string | null;
  media: MediaRef | null;
  rating: number | null;
}

export interface TestimonialsData extends SectionHeader {
  testimonials: Testimonial[];
}

export type Price = number | string | null;

export interface PricingPlan {
  id: UUID | null;
  name: string;
  price: Price;
  discount: number | null;
  discount_until: ISODate | null;
  discount_price: number | null;
  period: string | null;
  description: string | null;
  features: string[];
  featured: boolean;
  cta: CtaLink | null;
}

export interface PricingData extends SectionHeader {
  plans: PricingPlan[];
}

export type ContactFieldType =
  | "text"
  | "email"
  | "tel"
  | "textarea"
  | "select"
  | "checkbox";

export interface ContactField {
  key: string;
  label: string;
  type: ContactFieldType;
  required: boolean;
  placeholder: string | null;
  options: string[] | null;
}

export interface ContactData {
  title: string;
  subtitle: string | null;
  text: string | null;
  submit_label: string;
  fields: ContactField[];
}

export const BLOCK_TYPES = [
  "rich_text",
  "content_section",
  "image",
  "gallery",
  "video_embed",
  "quote",
  "code",
  "divider",
  "item_list",
  "cta",
  "faq",
  "testimonials",
  "pricing",
  "contact",
] as const;

export type BlockType = (typeof BLOCK_TYPES)[number];

export interface BlockDataMap {
  rich_text: RichTextData;
  content_section: ContentSectionData;
  image: ImageData;
  gallery: GalleryData;
  video_embed: VideoEmbedData;
  quote: QuoteData;
  code: CodeData;
  divider: DividerData;
  item_list: ItemListData;
  cta: CtaData;
  faq: FaqData;
  testimonials: TestimonialsData;
  pricing: PricingData;
  contact: ContactData;
}

export interface Block<Data = Record<string, unknown>> {
  id: UUID;
  placement_id: UUID;
  key: string | null;
  name: string;
  type: string;
  type_version: number;
  order: number;
  data: Data;
}

export type BlockOf<T extends BlockType> = Omit<Block, "type" | "data"> & {
  type: T;
  data: BlockDataMap[T];
};

export type KnownBlock = {
  [K in BlockType]: BlockOf<K>;
}[BlockType];

/** Known blocks plus a defensive fallback for new/unknown block types. */
export type AnyBlock = KnownBlock | Block;

export function isKnownBlockType(type: string): type is BlockType {
  return (BLOCK_TYPES as readonly string[]).includes(type);
}

/**
 * Narrow an `AnyBlock` to the typed union before switching on `block.type`.
 * Unknown/new block types return `false` and should be skipped.
 */
export function isKnownBlock(block: AnyBlock): block is KnownBlock {
  return isKnownBlockType(block.type);
}

/* ------------------------------------------------------------------ */
/* Errors                                                             */
/* ------------------------------------------------------------------ */

export interface ApiErrorDetail {
  msg: string;
  type?: string;
  loc?: (string | number)[];
}

export class PublicApiError extends Error {
  readonly status: number;
  readonly details: ApiErrorDetail[];
  readonly payload: unknown;
  readonly headers: Headers;

  constructor(
    status: number,
    details: ApiErrorDetail[],
    payload: unknown,
    headers: Headers,
  ) {
    super(details[0]?.msg ?? `Request failed with status ${status}`);
    this.name = "PublicApiError";
    this.status = status;
    this.details = details;
    this.payload = payload;
    this.headers = headers;
  }
}

export function isPublicApiError(error: unknown): error is PublicApiError {
  return error instanceof PublicApiError;
}

/**
 * Map a 422 form error to `{ fieldKey: [messages] }`.
 * The API uses `loc: ["parsed_body", "data", fieldKey]`.
 */
export function formFieldErrors(
  error: unknown,
): Record<string, string[]> {
  if (!(error instanceof PublicApiError)) {
    return {};
  }
  const out: Record<string, string[]> = {};
  for (const detail of error.details) {
    const loc = detail.loc;
    if (
      loc?.[0] === "parsed_body" &&
      loc[1] === "data" &&
      typeof loc[2] === "string"
    ) {
      (out[loc[2]] ??= []).push(detail.msg);
    }
  }
  return out;
}

/** Read `Retry-After` seconds from a 429, if present. */
export function retryAfterSeconds(error: unknown): number | null {
  if (!(error instanceof PublicApiError)) {
    return null;
  }
  const raw = error.headers.get("retry-after");
  if (!raw) {
    return null;
  }
  const value = Number.parseInt(raw, 10);
  return Number.isFinite(value) ? value : null;
}

/* ------------------------------------------------------------------ */
/* Helpers                                                            */
/* ------------------------------------------------------------------ */

/** Origin of the API base URL (which includes `/api`). */
export function apiOriginFromBaseUrl(baseUrl: string): string {
  return new URL(baseUrl).origin;
}

/**
 * Media URLs are absolute and public in the API contract, so this is a
 * passthrough kept for symmetry with `mediaSrc`. It tolerates a relative value
 * defensively, but callers should not depend on that.
 */
export function resolveMediaUrl(url: string, apiOrigin?: string): string {
  return apiOrigin && !/^[a-z][a-z0-9+.-]*:/i.test(url)
    ? new URL(url, apiOrigin).href
    : url;
}

/** Read `media.url`, or `null` when the media slot is missing. */
export function mediaSrc(
  media: MediaRef | null | undefined,
  apiOrigin?: string,
): string | null {
  return media ? resolveMediaUrl(media.url, apiOrigin) : null;
}

/** Clamp the site setting to the list endpoint's maximum page size. */
export function feedPageSize(
  settings: Pick<SiteSettings, "posts_per_page">,
  max = 100,
): number {
  return Math.min(Math.max(settings.posts_per_page, 1), max);
}

/** Join slug arrays into the comma-separated form the API expects. */
export function csv(
  values: string[] | string | undefined,
): string | undefined {
  if (!values) {
    return undefined;
  }
  const parts = (Array.isArray(values) ? values : values.split(","))
    .map((value) => value.trim())
    .filter(Boolean);
  return parts.length ? parts.join(",") : undefined;
}

export function bestAlt(
  blockAlt: string | null | undefined,
  media: MediaRef | null | undefined,
): string {
  return blockAlt?.trim() || media?.alt_text?.trim() || "";
}

/* ------------------------------------------------------------------ */
/* Query parameters                                                   */
/* ------------------------------------------------------------------ */

export interface PageParams {
  page?: number;
  per_page?: number;
}

export interface PostListParams extends PageParams {
  orderby?: "date" | "modified" | "title" | "slug";
  order?: "asc" | "desc";
  before?: ISODateTime;
  after?: ISODateTime;
  /** Comma-separated category slugs. */
  categories?: string;
  /** Comma-separated tag slugs. */
  tags?: string;
  sticky?: boolean;
  search?: string;
}

export interface TaxonomyListParams extends PageParams {
  orderby?: "name" | "slug" | "count";
  order?: "asc" | "desc";
}

/* ------------------------------------------------------------------ */
/* Client                                                             */
/* ------------------------------------------------------------------ */

/**
 * Server accepts strings and booleans; `null` is treated as absent.
 * Keys must match the block's declared `fields[].key` values; unknown keys are
 * rejected by the server, which a plain record type cannot enforce.
 */
export type ContactFormValue = string | boolean | null;
export type ContactFormData = Record<string, ContactFormValue>;

export interface PublicApiOptions {
  /** API root including `/api`, e.g. `https://site.example.com/api`. */
  baseUrl: string;
  /** Custom fetch, for SSR or tests. */
  fetch?: typeof fetch;
  /** Extra headers, for tracing or a server-side proxy. */
  headers?: HeadersInit;
}

interface RequestOptions {
  method?: "GET" | "POST";
  query?: object;
  body?: unknown;
  headers?: HeadersInit;
}

export interface PublicApi {
  getSettings(): Promise<SiteSettings>;
  listPosts(params?: PostListParams): Promise<Paginated<PostSummary>>;
  getPost(slug: string): Promise<PostDetail>;
  listCategories(
    params?: TaxonomyListParams,
  ): Promise<Paginated<Category>>;
  listTags(params?: TaxonomyListParams): Promise<Paginated<Tag>>;
  resolvePage(path?: string): Promise<Page>;
  getPage(slug: string): Promise<Page>;
  submitContactForm(
    placementId: string,
    data: ContactFormData,
  ): Promise<FormReceipt>;
}

function toQuery(params?: object): string {
  if (!params) {
    return "";
  }
  const search = new URLSearchParams();
  for (const [key, value] of Object.entries(params)) {
    if (value === undefined || value === null) {
      continue;
    }
    if (typeof value === "string" && value === "") {
      continue;
    }
    search.set(key, String(value));
  }
  const query = search.toString();
  return query ? `?${query}` : "";
}

function extractErrorDetails(payload: unknown): ApiErrorDetail[] {
  if (payload && typeof payload === "object" && "detail" in payload) {
    const detail = (payload as { detail?: unknown }).detail;
    if (Array.isArray(detail)) {
      const parsed = detail.filter(
        (item): item is ApiErrorDetail =>
          !!item &&
          typeof item === "object" &&
          typeof (item as { msg?: unknown }).msg === "string",
      );
      if (parsed.length) {
        return parsed;
      }
    }
  }
  if (typeof payload === "string" && payload.trim()) {
    return [{ msg: payload.trim().slice(0, 500) }];
  }
  return [{ msg: "Request failed" }];
}

export class PublicApiClient implements PublicApi {
  private readonly baseUrl: string;
  private readonly fetchImpl: typeof fetch;
  private readonly defaultHeaders: HeadersInit;

  constructor(options: PublicApiOptions) {
    this.baseUrl = options.baseUrl.replace(/\/+$/, "");
    this.fetchImpl =
      options.fetch ?? ((input, init) => globalThis.fetch(input, init));
    this.defaultHeaders = options.headers ?? {};
  }

  getSettings(): Promise<SiteSettings> {
    return this.request<SiteSettings>("/site/settings/");
  }

  listPosts(
    params: PostListParams = {},
  ): Promise<Paginated<PostSummary>> {
    return this.request<Paginated<PostSummary>>("/content/posts/", {
      query: params,
    });
  }

  getPost(slug: string): Promise<PostDetail> {
    return this.request<PostDetail>(
      `/content/posts/${encodeURIComponent(slug)}/`,
    );
  }

  listCategories(
    params: TaxonomyListParams = {},
  ): Promise<Paginated<Category>> {
    return this.request<Paginated<Category>>("/content/categories/", {
      query: params,
    });
  }

  listTags(
    params: TaxonomyListParams = {},
  ): Promise<Paginated<Tag>> {
    return this.request<Paginated<Tag>>("/content/tags/", {
      query: params,
    });
  }

  resolvePage(path = "/"): Promise<Page> {
    return this.request<Page>("/site/pages/resolve/", {
      query: { path },
    });
  }

  getPage(slug: string): Promise<Page> {
    return this.request<Page>(
      `/site/pages/${encodeURIComponent(slug)}/`,
    );
  }

  submitContactForm(
    placementId: string,
    data: ContactFormData,
  ): Promise<FormReceipt> {
    return this.request<FormReceipt>(
      `/site/forms/${encodeURIComponent(placementId)}/submissions/`,
      {
        method: "POST",
        body: { data },
      },
    );
  }

  private async request<T>(
    path: string,
    options: RequestOptions = {},
  ): Promise<T> {
    const headers = new Headers(this.defaultHeaders);
    if (options.headers) {
      new Headers(options.headers).forEach((value, key) => {
        headers.set(key, value);
      });
    }
    if (!headers.has("accept")) {
      headers.set("accept", "application/json");
    }
    if (options.body !== undefined && !headers.has("content-type")) {
      headers.set("content-type", "application/json");
    }

    const url = this.buildUrl(path, options.query);
    const response = await this.fetchImpl(url, {
      method: options.method ?? "GET",
      headers,
      credentials: "omit",
      body:
        options.body === undefined
          ? undefined
          : JSON.stringify(options.body),
    });

    const text = await response.text();
    let payload: unknown;
    if (text) {
      try {
        payload = JSON.parse(text);
      } catch {
        payload = text;
      }
    }

    if (!response.ok) {
      throw new PublicApiError(
        response.status,
        extractErrorDetails(payload),
        payload,
        response.headers,
      );
    }

    return payload as T;
  }

  private buildUrl(path: string, query?: object): string {
    const suffix = path.startsWith("/") ? path : `/${path}`;
    const normalized = suffix.endsWith("/") ? suffix : `${suffix}/`;
    return `${this.baseUrl}${normalized}${toQuery(query)}`;
  }
}

export function createPublicApi(options: PublicApiOptions): PublicApi {
  return new PublicApiClient(options);
}
