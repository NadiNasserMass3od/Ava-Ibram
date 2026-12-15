import { neon } from '@neondatabase/serverless';

// بعض الأدوات بتنسخ الـconnection string ومعاه كلمة psql أو علامات تنصيص — بننضّفه هنا
// كمان، عشان أي شكل يتحط في السر يشتغل من غير ما نفشل في وقت التشغيل.
export function cleanDatabaseUrl(value) {
  return String(value ?? '')
    .replace(/\r/g, '')
    .trim()
    .replace(/^psql\s+/, '')
    .replace(/^['"]/, '')
    .replace(/['"]$/, '')
    .trim();
}

export function makeSql(env) {
  const url = cleanDatabaseUrl(env.DATABASE_URL);
  if (!url) throw new Error('DATABASE_URL is not set');
  const raw = neon(url);

  // بنرجّع دايماً مصفوفة صفوف، سواء الدريفر رجّع مصفوفة أو كائن فيه rows
  const run = async (strings, ...values) => {
    const result = await raw(strings, ...values);
    if (Array.isArray(result)) return result;
    if (result && Array.isArray(result.rows)) return result.rows;
    return [];
  };

  // معاملة واحدة: كل الاستعلامات بتتنفذ مع بعض، لو واحد فشل مفيش حاجة بتتحفظ
  run.transaction = async (queries) => await raw.transaction(queries);

  return run;
}
