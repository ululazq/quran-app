// Regenerates assets/data from the public APIs. Run: node tool/build_data.mjs
import { mkdirSync, writeFileSync } from 'node:fs';

const get = async (url) => {
  const res = await fetch(url);
  if (!res.ok) throw new Error(`${url}: ${res.status}`);
  return res.json();
};

const [arabic, indonesian, names, reciters] = await Promise.all([
  get('https://api.alquran.cloud/v1/quran/quran-uthmani').then((r) => r.data.surahs),
  get('https://api.alquran.cloud/v1/quran/id.indonesian').then((r) => r.data.surahs),
  get('https://equran.id/api/v2/surat').then((r) => r.data),
  get('https://mp3quran.net/api/v3/reciters?language=eng').then((r) => r.reciters),
]);

mkdirSync('assets/data/quran', { recursive: true });
let total = 0;
const surahs = arabic.map((s, i) => {
  const ar = s.ayahs.map((a) => a.text.replace(/^\uFEFF/, ''));
  const id = indonesian[i].ayahs.map((a) => a.text);
  if (ar.length !== id.length || ar.length !== names[i].jumlahAyat) {
    throw new Error(`Ayah count mismatch in surah ${s.number}`);
  }
  total += ar.length;
  writeFileSync(`assets/data/quran/${s.number}.json`, JSON.stringify({ ar, id }));
  return {
    number: s.number,
    name: names[i].namaLatin,
    englishName: s.englishName,
    nameArabic: s.name,
    meaning: names[i].arti,
    verses: ar.length,
    revelationType: s.revelationType,
  };
});
if (surahs.length !== 114 || total !== 6236) throw new Error(`Incomplete: ${surahs.length}/${total}`);
writeFileSync('assets/data/surahs.json', JSON.stringify(surahs));

const compact = reciters.map(({ id, name, moshaf }) => ({
  id,
  name,
  moshaf: moshaf
    .filter((m) => m.surah_total >= 114)
    .map(({ id, name, server, surah_total }) => ({ id, name, server, surah_total })),
})).filter((r) => r.moshaf.length > 0);
writeFileSync('assets/data/reciters.json', JSON.stringify({ reciters: compact }));
console.log(`${surahs.length} surahs, ${total} ayahs, ${compact.length} reciters`);
