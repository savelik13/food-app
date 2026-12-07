// Builds the installable website in docs/ (served by GitHub Pages) from mockup/index.html.
// Run: node build.mjs
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { deflateSync } from 'node:zlib';
import { createHash } from 'node:crypto';

const src = readFileSync('mockup/index.html', 'utf8');
const version = createHash('sha256').update(src).digest('hex').slice(0, 10); // lets open apps notice an update
mkdirSync('docs', { recursive: true });

const head = `<!doctype html>
<html lang="he" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta name="theme-color" content="#2E6A4E">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-status-bar-style" content="default">
<meta name="apple-mobile-web-app-title" content="מה מבשלים">
<link rel="manifest" href="manifest.json">
<link rel="icon" type="image/png" href="icon-192.png">
<link rel="apple-touch-icon" href="apple-touch-icon.png">
<style>
:root{color-scheme:light;padding-top:env(safe-area-inset-top,0px);padding-bottom:env(safe-area-inset-bottom,0px)}
body{margin:0;-webkit-text-size-adjust:100%}
img{max-width:100%}
[hidden]{display:none!important}
</style>
</head>
<body>
`;
writeFileSync('docs/index.html', head + src.replace("const VERSION='dev'", `const VERSION='${version}'`) + '\n</body>\n</html>\n');

writeFileSync('docs/manifest.json', JSON.stringify({
  name: 'מה מבשלים?',
  short_name: 'מה מבשלים',
  lang: 'he',
  dir: 'rtl',
  start_url: '.',
  scope: '.',
  display: 'standalone',
  background_color: '#F2F5F0',
  theme_color: '#2E6A4E',
  icons: [
    { src: 'icon-192.png', sizes: '192x192', type: 'image/png' },
    { src: 'icon-512.png', sizes: '512x512', type: 'image/png', purpose: 'any maskable' },
  ],
}, null, 2));

// App icon: herb-green square with a white plate (ring) and a saffron dot, drawn pixel by pixel.
function png(size) {
  const raw = Buffer.alloc((size * 4 + 1) * size);
  const c = size / 2;
  for (let y = 0; y < size; y++) {
    raw[y * (size * 4 + 1)] = 0;
    for (let x = 0; x < size; x++) {
      const d = Math.hypot(x + 0.5 - c, y + 0.5 - c) / size;
      let col = [0x2e, 0x6a, 0x4e];
      if (d < 0.30 && d > 0.22) col = [0xff, 0xff, 0xff];
      else if (d <= 0.22 && d > 0.20) col = [0xe1, 0xee, 0xe5];
      else if (d <= 0.20) col = [0xff, 0xff, 0xff];
      if (d <= 0.08) col = [0xe8, 0xa3, 0x3d];
      const o = y * (size * 4 + 1) + 1 + x * 4;
      raw[o] = col[0]; raw[o + 1] = col[1]; raw[o + 2] = col[2]; raw[o + 3] = 255;
    }
  }
  const crcTable = Array.from({ length: 256 }, (_, n) => { let k = n; for (let i = 0; i < 8; i++) k = k & 1 ? 0xedb88320 ^ (k >>> 1) : k >>> 1; return k >>> 0; });
  const crc = (b) => { let k = 0xffffffff; for (const x of b) k = crcTable[(k ^ x) & 255] ^ (k >>> 8); return (k ^ 0xffffffff) >>> 0; };
  const chunk = (type, data) => {
    const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
    const td = Buffer.concat([Buffer.from(type), data]);
    const cr = Buffer.alloc(4); cr.writeUInt32BE(crc(td));
    return Buffer.concat([len, td, cr]);
  };
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(size, 0); ihdr.writeUInt32BE(size, 4);
  ihdr[8] = 8; ihdr[9] = 6; ihdr[10] = 0; ihdr[11] = 0; ihdr[12] = 0;
  return Buffer.concat([
    Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
    chunk('IHDR', ihdr), chunk('IDAT', deflateSync(raw)), chunk('IEND', Buffer.alloc(0)),
  ]);
}
writeFileSync('docs/icon-192.png', png(192));
writeFileSync('docs/icon-512.png', png(512));
writeFileSync('docs/apple-touch-icon.png', png(180));
writeFileSync('docs/.nojekyll', '');
console.log('Built docs/');
