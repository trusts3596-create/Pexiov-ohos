// Converts NexioUI (github.com/HaoZai000/NexioUI, tag 0.1.11) Compose ImageVector definitions
// into plain SVG files for HarmonyOS rawfile resources (see docs/icon-sources.md).
// Usage:
//   1) download the needed icon .kt files into <srcDir> (default ./icons):
//      https://raw.githubusercontent.com/HaoZai000/NexioUI/0.1.11/nexioui/src/commonMain/kotlin/com/haooz/nexioui/icon/{basic,extended}/<Name>.kt
//      -> icons/ext_<Name>.kt / icons/basic_<Name>.kt (also icons/NexioIcons.kt)
//   2) node tools/convert-nexioui-icons.js <srcDir> <outDir>

const fs = require('fs');
const path = require('path');

const SRC = process.argv[2] ? path.resolve(process.argv[2]) : path.join(__dirname, 'icons');
const OUT = process.argv[3];
if (!OUT) { console.error('usage: node convert-nexioui-icons.js <srcDir> <outDir>'); process.exit(1); }
fs.mkdirSync(OUT, { recursive: true });

function fmt(n) {
  const v = Math.round(Number(n) * 10) / 10;
  return (Object.is(v, -0) ? 0 : v).toString();
}

function parseArgs(str) {
  return str.split(',').map(s => s.trim()).filter(s => s.length > 0).map(v => parseFloat(v.replace(/f$/, '')));
}

// ---------- extended icons (PathNode lists with group flip) ----------
function parseRegular(file, name) {
  const text = fs.readFileSync(path.join(SRC, file), 'utf8');
  const marker = `val NexioIcons.Regular.${name}: ImageVector`;
  const start = text.indexOf(marker);
  if (start < 0) throw new Error(`Regular.${name} not found in ${file}`);
  let end = text.indexOf('\nval NexioIcons.', start + marker.length);
  if (end < 0) end = text.length;
  const block = text.slice(start, end);
  const vw = parseFloat((block.match(/viewportWidth\s*=\s*([\d.]+)f/) || [])[1]);
  const vh = parseFloat((block.match(/viewportHeight\s*=\s*([\d.]+)f/) || [])[1]);
  if (!vw || !vh) throw new Error(`viewport missing in ${file}`);

  const lines = block.split(/\r?\n/);
  const out = [];
  let groupTransform = null;
  let inGroup = false;
  let current = null; // { d: [], fillRule }
  let depthGroup = 0;

  const flushPath = () => {
    if (current && current.d.length > 0 && groupTransform) {
      out.push(`<g transform="${groupTransform}"><path fill="#000" fill-rule="${current.fillRule}" d="${current.d.join(' ')}"/></g>`);
    }
    current = null;
  };

  for (const raw of lines) {
    const line = raw.trim();
    const g = line.match(/^group\((.*)\)\s*\{/);
    if (g && !inGroup) {
      const params = {};
      g[1].split(',').forEach(p => {
        const kv = p.split('=').map(s => s.trim());
        if (kv.length === 2) params[kv[0]] = parseFloat(kv[1]);
      });
      const sx = params.scaleX === undefined ? 1 : params.scaleX;
      const sy = params.scaleY === undefined ? 1 : params.scaleY;
      const tx = params.translationX === undefined ? 0 : params.translationX;
      const ty = params.translationY === undefined ? 0 : params.translationY;
      groupTransform = `translate(${fmt(tx)} ${fmt(ty)}) scale(${sx} ${sy})`;
      inGroup = true;
      depthGroup = 1;
      continue;
    }
    if (inGroup) {
      if (line === '}' || line === '},') {
        depthGroup--;
        if (depthGroup <= 0) { flushPath(); inGroup = false; groupTransform = null; }
        continue;
      }
      if (line.startsWith('addPath(')) { flushPath(); current = { d: [], fillRule: 'nonzero' }; continue; }
      if (current && line.startsWith('pathFillType')) {
        current.fillRule = line.includes('EvenOdd') ? 'evenodd' : 'nonzero';
        continue;
      }
      const m = line.match(/^PathNode\.([A-Za-z]+)\((.*)\),?$/);
      if (m && current) {
        const kind = m[1];
        const a = parseArgs(m[2]);
        if (kind === 'MoveTo') current.d.push(`M${fmt(a[0])} ${fmt(a[1])}`);
        else if (kind === 'LineTo') current.d.push(`L${fmt(a[0])} ${fmt(a[1])}`);
        else if (kind === 'QuadTo') current.d.push(`Q${fmt(a[0])} ${fmt(a[1])} ${fmt(a[2])} ${fmt(a[3])}`);
        else if (kind === 'HorizontalTo') current.d.push(`H${fmt(a[0])}`);
        else if (kind === 'VerticalTo') current.d.push(`V${fmt(a[0])}`);
        else if (kind === 'Close') current.d.push('Z');
        else throw new Error(`unsupported PathNode.${kind} in ${file}`);
        continue;
      }
      if (line.startsWith('fill') && !line.startsWith('fillAlpha')) continue;
      if (line.startsWith('fillAlpha')) continue;
    }
  }
  flushPath();
  if (out.length === 0) throw new Error(`no paths parsed for ${file}`);
  return { vw, vh, body: out.join('') };
}

// ---------- basic icons (DSL path builder) ----------
function parseBasic(file, name) {
  const text = fs.readFileSync(path.join(SRC, file), 'utf8');
  const marker = `val NexioIcons.Basic.${name}: ImageVector`;
  const start = text.indexOf(marker);
  if (start < 0) throw new Error(`Basic.${name} not found in ${file}`);
  const block = text.slice(start);
  const vb = block.match(/ImageVector\.Builder\([^)]*?,\s*([\d.]+)f,\s*([\d.]+)f\)/);
  const vw = vb ? parseFloat(vb[1]) : parseFloat((block.match(/viewportWidth\s*=\s*([\d.]+)f/) || [])[1]);
  const vh = vb ? parseFloat(vb[2]) : parseFloat((block.match(/viewportHeight\s*=\s*([\d.]+)f/) || [])[1]);
  const d = [];
  const re = /^\s*(moveTo|lineTo|curveTo|quadTo|close)\((.*)\)\s*$/gm;
  let m;
  while ((m = re.exec(block))) {
    const a = parseArgs(m[2]);
    if (m[1] === 'moveTo') d.push(`M${fmt(a[0])} ${fmt(a[1])}`);
    else if (m[1] === 'lineTo') d.push(`L${fmt(a[0])} ${fmt(a[1])}`);
    else if (m[1] === 'curveTo') d.push(`C${fmt(a[0])} ${fmt(a[1])} ${fmt(a[2])} ${fmt(a[3])} ${fmt(a[4])} ${fmt(a[5])}`);
    else if (m[1] === 'quadTo') d.push(`Q${fmt(a[0])} ${fmt(a[1])} ${fmt(a[2])} ${fmt(a[3])}`);
    else if (m[1] === 'close') d.push('Z');
  }
  if (d.length === 0) throw new Error(`no path DSL parsed for ${file}`);
  const fillRule = block.includes('PathFillType.EvenOdd') ? 'evenodd' : 'nonzero';
  return { vw, vh, body: `<g transform="translate(0 ${fmt(vh)}) scale(1 -1)"><path fill="#000" fill-rule="${fillRule}" d="${d.join(' ')}"/></g>` };
}

function writeSvg(icon, parsed) {
  const svg = `<?xml version="1.0" encoding="utf-8"?>\n` +
    `<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 ${parsed.vw} ${parsed.vh}">${parsed.body}</svg>\n`;
  fs.writeFileSync(path.join(OUT, icon + '.svg'), svg);
}

// icon name -> converter
const CATALOG = [
  ['ic_promotions', () => parseRegular('ext_Promotions.kt', 'Promotions')],
  ['ic_sort', () => parseRegular('ext_Sort.kt', 'Sort')],
  ['ic_search', () => parseBasic('basic_Search.kt', 'Search')],
  ['ic_favorites', () => parseRegular('ext_Favorites.kt', 'Favorites')],
  ['ic_favorites_fill', () => parseRegular('ext_FavoritesFill.kt', 'FavoritesFill')],
  ['ic_contacts_circle', () => parseRegular('ext_ContactsCircle.kt', 'ContactsCircle')],
  ['ic_chevron_backward', () => parseRegular('ext_ChevronBackward.kt', 'ChevronBackward')],
  ['ic_chevron_forward', () => parseRegular('ext_ChevronForward.kt', 'ChevronForward')],
  ['ic_download', () => parseRegular('ext_Download.kt', 'Download')],
  ['ic_settings', () => parseRegular('ext_Settings.kt', 'Settings')],
  ['ic_hide', () => parseRegular('ext_Hide.kt', 'Hide')],
  ['ic_filter', () => parseRegular('ext_Filter.kt', 'Filter')],
  ['ic_refresh', () => parseRegular('ext_Refresh.kt', 'Refresh')],
  ['ic_close', () => parseRegular('ext_Close.kt', 'Close')],
  ['ic_expand_less', () => parseRegular('ext_ExpandLess.kt', 'ExpandLess')],
  ['ic_expand_more', () => parseRegular('ext_ExpandMore.kt', 'ExpandMore')],
  ['ic_play', () => parseRegular('ext_Play.kt', 'Play')],
];

for (const [name, fn] of CATALOG) {
  try {
    const parsed = fn();
    writeSvg(name, parsed);
    console.log('OK  ', name, `${parsed.vw}x${parsed.vh}`, (fs.statSync(path.join(OUT, name + '.svg')).size) + 'B');
  } catch (e) {
    console.log('FAIL', name, e.message);
  }
}
