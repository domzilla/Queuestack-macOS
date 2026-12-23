#!/usr/bin/env node
// Generates the app icon (Icon Composer bundle) from code.
//
//   node assets/generate-icon.js                          Rebuild Icon.icon in the project
//   node assets/generate-icon.js <palette> <output.icon>  Write a colour variant somewhere else
//
// To add a colour variant, add an entry to `palettes`. Manual edits made in Icon Composer are overwritten.

const fs = require('fs');
const path = require('path');

const projectIcon = path.join(__dirname, '../src/Queuestack/Resources/Icon.icon');

// Colours are sRGB; pairs are gradients from top to bottom. `dark` applies to the Dark appearance.
// Clear and Tinted use the same greys for every palette.
const palettes = {
  ocean: {
    tile: ['#43a4e4', '#1a50b8'],
    disc: ['#3c9ce0', '#1b55bd'],
    text: '#5f88c8',
    back1: ['#f3faff', '#d6eafa'],
    back2: ['#e3f3fc', '#bfddf5'],
    grid: ['#8fdcfb', '#96b8f0'],
    dark: {
      check: ['#48a9e8', '#1d58c0'],
      front: ['#61b8f0', '#2562c6'],
      back1: ['#4292d2', '#2059ab'],
      back2: ['#3879b4', '#1b4a89'],
      grid: ['#61a1da', '#5686d2'],
    },
  },
};

// MARK: - Shapes (1024 x 1024 canvas)
// Everything is a closed outline because Icon Composer replaces fills and ignores strokes.

const center = 512;
const round = v => +v.toFixed(3);

// Rounded rectangle with Apple's continuous corner curve.
function card(x, y, w, h, radius) {
  const curve = [
    [1.52866471, 0], [1.08849323, 0], [.86840689, 0], [.63149399, .074911], [.37282392, .16905899],
    [.16906013, .37282401], [.07491176, .63149399], [0, .86840701], [0, 1.08849299], [0, 1.52866483],
  ];
  const r = Math.min(radius, h / 2 / 1.52866483);
  const corners = [
    curve.map(([a, b]) => [x + w - a * r, y + b * r]),
    curve.map(([a, b]) => [x + w - a * r, y + h - b * r]).reverse(),
    curve.map(([a, b]) => [x + a * r, y + h - b * r]),
    curve.map(([a, b]) => [x + a * r, y + b * r]).reverse(),
  ];
  const d = corners.map((corner, i) => {
    const p = corner.map(point => point.map(round).join(' '));
    return `${i ? 'L' : 'M'}${p[0]}C${p[1]} ${p[2]} ${p[3]}C${p[4]} ${p[5]} ${p[6]}C${p[7]} ${p[8]} ${p[9]}`;
  }).join('');
  return `<path d="${d}Z"/>`;
}

// Tick with round ends and a sharp corner.
function tick(start, corner, end, half) {
  const normal = (p, q) => {
    const length = Math.hypot(q[0] - p[0], q[1] - p[1]);
    return [-(q[1] - p[1]) / length * half, (q[0] - p[0]) / length * half];
  };
  const point = (p, n, side) => `${round(p[0] + side * n[0])} ${round(p[1] + side * n[1])}`;
  const arc = `A${half} ${half} 0 0 1 `;
  const n1 = normal(start, corner), n2 = normal(corner, end);
  const det = n1[0] * n2[1] - n1[1] * n2[0], sq = half * half;
  const inner = `${round(corner[0] - (sq * n2[1] - sq * n1[1]) / det)} ${round(corner[1] - (n1[0] * sq - n2[0] * sq) / det)}`;
  return `<path d="M${point(start, n1, 1)}${arc}${point(start, n1, -1)}L${inner}L${point(end, n2, -1)}`
    + `${arc}${point(end, n2, 1)}L${point(corner, n2, 1)}${arc}${point(corner, n1, 1)}Z"/>`;
}

const rect = (x, y, w, h, radius = '') =>
  `<rect x="${round(x)}" y="${round(y)}" width="${round(w)}" height="${round(h)}"${radius && ` rx="${radius}"`}/>`;

function shapes() {
  const w = 752, h = 376, radius = 102;
  const shrink = .855;              // Size of each waiting card relative to the one in front of it
  const rise = [107, 107 * shrink]; // How far each waiting card peeks out
  const top = 508 + (rise[0] + rise[1] - h) / 2;

  const waitingCard = (scale, y) => card(center - w * scale / 2, y, w * scale, h * scale, radius * scale);

  const cy = top + h / 2, discRadius = 102, cx = center - w / 2 + h / 2 + 2;
  const textX = cx + discRadius + 48, textWidth = center + w / 2 - 78 - textX;

  const gridLine = 9;
  const grid = [256, 512, 768].map(v => rect(v - gridLine / 2, 0, gridLine, 1024) + rect(0, v - gridLine / 2, 1024, gridLine));

  return {
    check: tick([cx - 41, cy + 4], [cx - 12, cy + 34], [cx + 42, cy - 33], 14),
    disc: `<circle cx="${cx}" cy="${round(cy)}" r="${discRadius}"/>`,
    title: rect(textX, cy - 49, textWidth, 34, 17),
    note: rect(textX, cy + 16, textWidth * .62, 34, 17),
    front: card(center - w / 2, top, w, h, radius),
    back1: waitingCard(shrink, top - rise[0]),
    back2: waitingCard(shrink ** 2, top - rise[0] - rise[1]),
    grid: grid.join(''),
  };
}

// MARK: - icon.json

const color = hex => {
  const channel = i => (parseInt(hex.slice(i, i + 2), 16) / 255).toFixed(5);
  return `srgb:${channel(1)},${channel(3)},${channel(5)},${hex.length > 7 ? channel(7) : '1.00000'}`;
};

const fill = value => Array.isArray(value)
  ? { 'linear-gradient': value.map(color), orientation: { start: { x: .5, y: 0 }, stop: { x: .5, y: 1 } } }
  : { solid: color(value) };

// Different values per appearance; `mono` covers Clear and Tinted.
const perAppearance = (key, light, dark, mono) => ({
  [`${key}-specializations`]: [
    { value: light },
    { appearance: 'dark', value: dark },
    ...(mono === undefined ? [] : [{ appearance: 'tinted', value: mono }]),
  ],
});

const layer = (name, light, dark, mono, options = {}) => ({
  'image-name': `${name}.svg`,
  name,
  glass: true,
  ...perAppearance('fill', fill(light), fill(dark), fill(mono)),
  ...options,
});

const group = (name, layers, options) => ({
  name,
  layers,
  lighting: 'individual',
  specular: true,
  'blur-material': null,
  ...options,
});

const fade = ([top, bottom], topAlpha, bottomAlpha) => [top + topAlpha, bottom + bottomAlpha];
const opaque = { translucency: { enabled: false, value: .5 } };
const white = '#ffffff';

function iconDocument(p) {
  return {
    ...perAppearance('fill', fill(p.tile), fill(['#313134', '#121214'])),
    groups: [
      group('Task', [
        layer('check', white, p.dark.check, white, { glass: false }),
        layer('disc', p.disc, white, '#3c3c3c'),
        layer('title', p.text, white, '#7c7c7c', { glass: false }),
        layer('note', p.text, white, '#7c7c7c', { glass: false, opacity: .55 }),
      ], { shadow: { kind: 'layer-color', opacity: .4 }, ...opaque }),

      // The fill is plain white; the glass translucency creates the gradient. The blur hides the card behind it.
      group('Front card', [
        layer('front', white, p.dark.front, white),
      ], {
        'blur-material': .5,
        shadow: { kind: 'neutral', opacity: .75 },
        ...perAppearance('translucency', { enabled: true, value: .62 }, { enabled: true, value: .4 }),
      }),

      group('Waiting cards', [
        layer('back1', fade(p.back1, 'd8', '18'), fade(p.dark.back1, 'd8', '20'), fade([white, white], 'a8', '18')),
        layer('back2', fade(p.back2, 'a8', '10'), fade(p.dark.back2, 'b4', '10'), fade([white, white], '70', '10')),
      ], { shadow: { kind: 'layer-color', opacity: .4 }, ...opaque }),

      group('Blueprint grid', [
        layer('grid', p.grid, p.dark.grid, white, { glass: false, opacity: .5 }),
      ], {
        specular: false,
        'blend-mode': 'plus-lighter',
        ...perAppearance('opacity', .26, .42, .3),
        shadow: { kind: 'none', opacity: .5 },
        ...opaque,
      }),
    ],
    'supported-platforms': { squares: ['macOS'] },
  };
}

// MARK: - Output

const [name = 'ocean', output] = process.argv.slice(2);
if (!Object.hasOwn(palettes, name) || (process.argv.length > 2 && !output)) {
  console.error(`Usage: generate-icon.js [<palette> <output.icon>]\nPalettes: ${Object.keys(palettes).join(', ')}`);
  process.exit(1);
}

const icon = output || projectIcon;
fs.mkdirSync(path.join(icon, 'Assets'), { recursive: true });
for (const [shape, body] of Object.entries(shapes())) {
  fs.writeFileSync(path.join(icon, 'Assets', `${shape}.svg`),
    `<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">${body}</svg>\n`);
}
fs.writeFileSync(path.join(icon, 'icon.json'), JSON.stringify(iconDocument(palettes[name]), null, 2));
console.log(`Wrote ${path.relative(process.cwd(), icon)}`);
