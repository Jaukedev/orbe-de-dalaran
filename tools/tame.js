// Bestias domables de cmangos classic (creature_template: Family > 0 y CreatureTypeFlags & 1)
// con su lugar: el de Polestar_QuestDB si lo tiene (es de Forever), si no el aparecimiento de
// cmangos (tabla creature) pasado a coordenadas de mapa con los bordes de Polestar_Codex/Meta.lua.
// Uso: node tame.js <classic.sql> <Npcs.lua> <Meta.lua> > tame.tsv
const fs = require('fs');
const [sqlPath, npcsPath, metaPath] = process.argv.slice(2);
const sql = fs.readFileSync(sqlPath, 'utf8');

// Columnas del CREATE TABLE, en orden
const create = sql.indexOf('CREATE TABLE `creature_template`');
const body = sql.slice(create, sql.indexOf(') ENGINE', create));
const cols = [...body.matchAll(/^\s*`(\w+)`/gm)].map(m => m[1]);
const C = n => { const i = cols.indexOf(n); if (i < 0) throw new Error('sin columna ' + n); return i; };
const iE = C('Entry'), iN = C('Name'), iMin = C('MinLevel'), iMax = C('MaxLevel'), iF = C('Family'), iT = C('CreatureTypeFlags'), iR = C('Rank'), iM = C('ModelId1'), iS = C('MeleeBaseAttackTime');

// Tuplas de los INSERT de una tabla
function* tuples(s, table = 'creature_template') {
  const head = 'INSERT INTO `' + table + '` VALUES';
  let i = 0;
  for (;;) {
    const at = s.indexOf(head, i);
    if (at < 0) return;
    i = at + head.length;
    let row = null, field = '', inStr = false;
    for (; i < s.length; i++) {
      const ch = s[i];
      if (inStr) {
        if (ch === '\\') { field += s[++i]; continue; }
        if (ch === "'") { inStr = false; continue; }
        field += ch;
        continue;
      }
      if (ch === "'") { inStr = true; continue; }
      if (ch === '(') { row = []; field = ''; continue; }
      if (ch === ',' && row) { row.push(field); field = ''; continue; }
      if (ch === ')' && row) { row.push(field); yield row; row = null; field = ''; continue; }
      if (ch === ';' && !row) break;
      if (row) field += ch;
    }
  }
}

const FAM = { 1: 'Lobo', 2: 'Felino', 3: 'Araña', 4: 'Oso', 5: 'Jabalí', 6: 'Crocolisco', 7: 'Ave carroñera', 8: 'Cangrejo',
  9: 'Gorila', 11: 'Raptor', 12: 'Zancaalta', 20: 'Escórpido', 21: 'Tortuga', 24: 'Murciélago', 25: 'Hiena', 26: 'Búho',
  27: 'Serpiente alada' };

// dónde: id -> "zona x y" (primer punto) desde Npcs.lua de Polestar_QuestDB
const where = {};
const npcs = fs.readFileSync(npcsPath, 'utf8');
for (const m of npcs.matchAll(/^(\d+)\t'([^\n]*)/gm)) {
  const p = m[2].split(';');
  // formato: Nombre;zona;?;n;x;y;...
  const zone = parseInt(p[1], 10), x = parseFloat(p[4]), y = parseFloat(p[5]);
  if (zone > 0 && !isNaN(x)) where[m[1]] = [zone, x, y];
}

// Bordes de cada mapa de zona (era): left/right son la Y del mundo, top/bottom la X; c = continente
const frames = [];
for (const m of fs.readFileSync(metaPath, 'utf8').matchAll(/\[(\d+)\] = \{ c = (\d+), left = ([-\d.]+), right = ([-\d.]+), top = ([-\d.]+), bottom = ([-\d.]+) \}/g)) {
  const [id, c, left, right, top, bottom] = m.slice(1).map(Number);
  if (id === 947 || id === 1414 || id === 1415) continue; // mundo y continentes: queremos la zona
  frames.push({ id, c, left, right, top, bottom, area: (left - right) * (top - bottom) });
}
frames.sort((a, b) => a.area - b.area); // la zona más chica que lo contiene (los bordes se solapan)
function toZone(map, x, y) {
  for (const f of frames) {
    if (f.c !== map || y > f.left || y < f.right || x > f.top || x < f.bottom) continue;
    return [f.id, +((f.left - y) / (f.left - f.right) * 100).toFixed(1), +((f.top - x) / (f.top - f.bottom) * 100).toFixed(1)];
  }
}

// Mazmorras (mapa de cmangos) -> entrada [zona, x, y]
const ENTRANCE = { 30: [1416, 62.8, 59.0], 33: [1421, 44.8, 67.8], 36: [1436, 42.6, 71.7], 43: [1413, 46.0, 36.4],
  47: [1413, 42.3, 89.9], 48: [1440, 14.1, 14.0], 70: [1418, 44.6, 12.1], 90: [1426, 24.3, 39.8], 109: [1435, 69.6, 53.3],
  129: [1413, 49.0, 93.9], 189: [1420, 84.9, 32.4], 209: [1446, 38.7, 20.1], 229: [1428, 29.4, 38.1], 230: [1428, 29.4, 38.1],
  289: [1422, 69.7, 73.2], 309: [1434, 53.9, 17.6], 329: [1423, 27.0, 11.6], 349: [1443, 29.1, 62.5], 429: [1444, 59.0, 44.8] };

// Qué criatura sale en cada aparecimiento: la de la fila, o la de creature_spawn_entry, o la del
// grupo de aparecimiento (spawn_group de tipo criatura: raros y bichos que se turnan)
const spawnEntry = {}, groupEntries = {}, guidGroups = {}, creatureGroup = {};
for (const r of tuples(sql, 'creature_spawn_entry')) (spawnEntry[r[0]] = spawnEntry[r[0]] || []).push(r[1]);
for (const r of tuples(sql, 'spawn_group')) if (+r[2] === 0) creatureGroup[r[0]] = true;
for (const r of tuples(sql, 'spawn_group_entry')) if (creatureGroup[r[0]]) (groupEntries[r[0]] = groupEntries[r[0]] || []).push(r[1]);
for (const r of tuples(sql, 'spawn_group_spawn')) if (creatureGroup[r[0]]) (guidGroups[r[1]] = guidGroups[r[1]] || []).push(r[0]);
function entriesOf(r) {
  const ids = new Set(+r[1] ? [r[1]] : []);
  for (const id of spawnEntry[r[0]] || []) ids.add(id);
  for (const g of guidGroups[r[0]] || []) for (const id of groupEntries[g] || []) ids.add(id);
  return ids;
}

// Aparecimientos: id -> [[zona, x, y], ...] en los continentes; id -> mazmorra si sale en una
const spawns = {}, dungeon = {};
for (const r of tuples(sql, 'creature')) {
  const map = +r[2];
  if (map > 1) {
    if (ENTRANCE[map]) for (const id of entriesOf(r)) dungeon[id] = dungeon[id] || map;
    continue;
  }
  const z = toZone(map, +r[4], +r[5]);
  if (!z) continue;
  for (const id of entriesOf(r)) (spawns[id] = spawns[id] || []).push(z);
}
// La zona donde más aparece, y el punto más cercano al centro de esos
function bestSpawn(list) {
  const by = {};
  for (const s of list) (by[s[0]] = by[s[0]] || []).push(s);
  const pts = Object.values(by).sort((a, b) => b.length - a.length)[0];
  const cx = pts.reduce((t, p) => t + p[1], 0) / pts.length, cy = pts.reduce((t, p) => t + p[2], 0) / pts.length;
  return pts.reduce((b, p) => ((p[1] - cx) ** 2 + (p[2] - cy) ** 2 < (b[1] - cx) ** 2 + (b[2] - cy) ** 2 ? p : b));
}

let n = 0, placed = 0, total = 0, fromSpawn = 0;
const out = [];
for (const r of tuples(sql)) {
  total++;
  const fam = +r[iF], flags = +r[iT];
  if (!(fam > 0 && (flags & 1))) continue;
  n++;
  if (/TEST|\[UNUSED\]|Test Prop/i.test(r[iN])) continue; // restos de pruebas de Blizzard
  let w = where[r[iE]], inst = 0;
  if (!w && spawns[r[iE]]) { w = bestSpawn(spawns[r[iE]]); fromSpawn++; }
  if (!w && dungeon[r[iE]]) { inst = dungeon[r[iE]]; w = ENTRANCE[inst]; }
  if (!w) continue;
  placed++;
  out.push([r[iE], r[iN], r[iMin], r[iMax], fam, FAM[fam] || ('familia ' + fam), r[iR], w[0], w[1], w[2], r[iM], r[iS], inst].join('\t'));
}
process.stdout.write(out.join('\n') + '\n');
console.error(`filas: ${total}, domables: ${n}, con lugar en el mundo: ${placed} (${fromSpawn} desde cmangos)`);
if (!frames.length) throw new Error('sin bordes de mapas en ' + metaPath);
