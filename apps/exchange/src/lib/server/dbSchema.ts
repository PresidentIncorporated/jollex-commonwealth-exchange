import { env } from '$env/dynamic/private';

/**
 * Where JEX's functions live: `public` in production. The shared test database also holds the
 * federation and Jemporium, so JEX sits in its own schema there (SUPABASE_DB_SCHEMA=jex).
 */
export const dbSchema = (): string => env.SUPABASE_DB_SCHEMA || 'public';
