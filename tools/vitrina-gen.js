// Genera addon/OrbeDeDalaran/VitrinaData.lua: todo lo que se ve puesto (de Polestar_ItemDB)
// y todas las bestias domables (tame.tsv, sacado de cmangos classic-db por tame.js).
//
//   node vitrina-gen.js <AddOns> <tame.tsv> <item.tsv del Codex> > VitrinaData.lua
const fs = require('fs');
const [addons, tamePath, codexItems] = process.argv.slice(2);

// Nombres en español (Polestar_esMX) y en inglés (Codex) de respaldo
const es = { item: {}, npc: {} };
const names = fs.readFileSync(addons + '/Polestar_esMX/Names.lua', 'utf8');
for (const m of names.matchAll(/R\("(\w+)", \d+, \d+, \[\[\n([\s\S]*?)\]\]\)/g)) {
  if (!es[m[1]]) continue;
  for (const l of m[2].split('\n')) {
    const [id, n] = l.split('\t');
    if (id && n) es[m[1]][id] = decodeURIComponent(n);
  }
}
const en = {};
for (const l of fs.readFileSync(codexItems, 'utf8').split('\n')) {
  const [id, , n] = l.split('\t');
  if (id && n) en[id] = n;
}
const clean = s => s.replace(/[\t\n\]]/g, ' ');

// Ranuras que se ven en el personaje
const VISIBLE = new Set([1, 3, 4, 5, 6, 7, 8, 9, 10, 13, 14, 15, 16, 17, 19, 20, 21, 22, 23, 26]);
const items = new Map();
for (const f of ['Items.lua', 'Forever.lua']) { // Forever pisa a Era
  const s = fs.readFileSync(addons + '/Polestar_ItemDB/' + f, 'utf8');
  const reg = s.slice(s.indexOf('Register('), s.indexOf('RegisterLeveling') > 0 ? s.indexOf('RegisterLeveling') : undefined);
  for (const m of reg.matchAll(/\[(\d+)\]="(\d+) (\d+) (\d+) (\d+) (\d+) (\d+)/g)) {
    const [, id, inv, , req, q, cls, sub] = m;
    if (!VISIBLE.has(+inv)) continue;
    const name = es.item[id] || en[id];
    if (!name || /^(Monster|Deprecated|Test|OLD|\[PH\])/i.test(name)) continue;
    items.set(id, [id, inv, q, cls, sub, req, clean(name)].join('\t'));
  }
}

// Camisas y tabardos: Polestar_ItemDB no los guarda (no tienen estadísticas). Del Codex:
// los tabardos de su lista, las camisas por nombre. shortcut: camisas por nombre ("Shirt"); si
// el Codex agrega la ranura, usarla.
const skip = /^(Monster|Deprecated|Test|OLD|Unused|\[PH\])|\(Test\)|Chow/i;
const tabards = codexItems.replace(/item\.tsv$/, 'tabard.tsv');
for (const l of fs.readFileSync(tabards, 'utf8').split('\n')) {
  const [id, , n] = l.split('\t');
  if (id && n && !skip.test(n) && !items.has(id)) items.set(id, [id, 19, 1, 4, 0, 1, clean(es.item[id] || n)].join('\t'));
}
for (const [id, n] of Object.entries(en)) {
  if (/\bShirt\b/.test(n) && !skip.test(n) && !items.has(id)) items.set(id, [id, 4, 1, 4, 0, 1, clean(es.item[id] || n)].join('\t'));
}

const beasts = [];
for (const l of fs.readFileSync(tamePath, 'utf8').split('\n')) {
  const [id, name, min, max, fam, , rank, zone, x, y, model, speed, inst] = l.split('\t');
  if (!id) continue;
  beasts.push([id, min, max, fam, rank, zone, x, y, model, speed, inst || 0, clean(es.npc[id] || name)].join('\t'));
}

const long = s => { let e = ''; while (s.includes(']' + e + ']')) e += '='; return '[' + e + '[\n' + s + ']' + e + ']'; };
process.stdout.write(
  '-- Generado por tools/vitrina-gen.js. No editar.\n' +
  '-- Aspectos: id, ranura, calidad, clase, subclase, nivel requerido, nombre (de Polestar_ItemDB).\n' +
  '-- Bestias domables: id, nivel min, max, familia, rango (0 normal, 1 élite, 2 raro élite, 4 raro), mapa, x, y, modelo (ModelId1), ataque en ms,\n' +
  '-- mazmorra (mapa de cmangos; 0 = al aire libre, si no x y es la entrada), nombre\n' +
  '-- (cmangos classic-db: creature_template Family > 0 y CreatureTypeFlags & 1; lugar de Polestar_QuestDB\n' +
  '-- o, si no está, el aparecimiento de cmangos).\n' +
  'OrbeDeDalaran_Looks = ' + long([...items.values()].join('\n')) + '\n' +
  'OrbeDeDalaran_Beasts = ' + long(beasts.join('\n')) + '\n');
console.error(`aspectos: ${items.size}, bestias: ${beasts.length}`);
