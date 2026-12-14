import { neon } from '@neondatabase/serverless';

// كل الداتا بتعدي من هنا. في الاختبارات بنستبدلها بـPGlite بنفس الشكل (tagged template).
export function makeSql(env) {
  if (!env.DATABASE_URL) throw new Error('DATABASE_URL is not set');
  return neon(env.DATABASE_URL);
}
