import { Pool } from '@neondatabase/serverless';
import { drizzle, type NeonDatabase } from 'drizzle-orm/neon-serverless';
import { getEnv } from '../config/env.js';
import * as schema from './schema/index.js';

export type Database = NeonDatabase<typeof schema>;
export type DbTransaction = Parameters<Parameters<Database['transaction']>[0]>[0];
export type DbExecutor = Database | DbTransaction;

let poolInstance: Pool | null = null;
let dbInstance: Database | null = null;

export function getDb(): Database {
  if (dbInstance !== null) {
    return dbInstance;
  }

  const env = getEnv();
  poolInstance = new Pool({ connectionString: env.DATABASE_URL });
  dbInstance = drizzle(poolInstance, { schema });
  return dbInstance;
}

export async function closeDb(): Promise<void> {
  if (poolInstance !== null) {
    await poolInstance.end();
    poolInstance = null;
    dbInstance = null;
  }
}
