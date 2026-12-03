// Bestias domables de cmangos classic (creature_template: Family > 0 y CreatureTypeFlags & 1)
// cruzadas con Polestar_QuestDB (dónde aparecen). Uso: node tame.js <classic.sql> <Npcs.lua> > tame.tsv
const fs = require('fs');
const [sqlPath, npcsPath] = process.argv.slice(2);
const sql = fs.readFileSync(sqlPath, 'utf8');

// Columnas del CREATE TABLE, en orden
const create = sql.indexOf('CREATE TABLE `creature_template`');
const body = sql.slice(create, sql.indexOf(') ENGINE', create));
const cols = [...body.matchAll(/^\s*`(\w+)`/gm)].map(m => m[1]);
const C = n => { const i = cols.indexOf(n); if (i < 0) throw new Error('sin columna ' + n); return i; };
const iE = C('Entry'), iN = C('Name'), iMin = C('MinLevel'), iMax = C('MaxLevel'), iF = C('Family'), iT = C('CreatureTypeFlags'), iR = C('Rank'), iM = C('ModelId1'), iS = C('MeleeBaseAttackTime');

// Tuplas de los INSERT de creature_template
function* tuples(s) {
  let i = 0;
  for (;;) {
    const at = s.indexOf('INSERT INTO `creature_template` VALUES', i);
    if (at < 0) return;
    i = at + 38;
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

let n = 0, placed = 0, total = 0;
const out = [];
for (const r of tuples(sql)) {
  total++;
  const fam = +r[iF], flags = +r[iT];
  if (!(fam > 0 && (flags & 1))) continue;
  n++;
  const w = where[r[iE]];
  if (!w) continue;
  placed++;
  out.push([r[iE], r[iN], r[iMin], r[iMax], fam, FAM[fam] || ('familia ' + fam), r[iR], w[0], w[1], w[2], r[iM], r[iS]].join('\t'));
}
process.stdout.write(out.join('\n') + '\n');
console.error(`filas: ${total}, domables: ${n}, con lugar en el mundo: ${placed}`);
