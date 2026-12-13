import type { Context } from 'hono';
import type { ContentfulStatusCode } from 'hono/utils/http-status';

export interface PaginationMeta {
  page: number;
  limit: number;
  total: number;
}

export function ok<T>(
  c: Context,
  data: T,
  status: ContentfulStatusCode = 200,
  meta?: PaginationMeta,
): Response {
  return c.json(
    {
      ok: true,
      data,
      ...(meta ? { meta } : {}),
    },
    status,
  );
}

export function parsePagination(
  pageParam?: string,
  limitParam?: string,
  maxLimit = 100,
): { page: number; limit: number; offset: number } {
  const rawPage = Number.parseInt(pageParam ?? '1', 10);
  const rawLimit = Number.parseInt(limitParam ?? '20', 10);

  const page = Number.isFinite(rawPage) && rawPage >= 1 ? rawPage : 1;
  const limit =
    Number.isFinite(rawLimit) && rawLimit >= 1 ? Math.min(rawLimit, maxLimit) : 20;

  return {
    page,
    limit,
    offset: (page - 1) * limit,
  };
}
