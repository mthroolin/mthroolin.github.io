// Typeset every equation of the rendered HTML book with KaTeX at build time,
// so pages arrive with the math already drawn (no MathJax download or typesetting
// in the reader's browser). Run after `quarto render`:
//
//   NODE_PATH=<dir with node_modules containing katex> node prerender-math.js _output
//
// It also copies KaTeX's stylesheet and fonts into <output>/katex/ and links them.

const fs = require('fs');
const path = require('path');
const katex = require('katex');

const outDir = path.resolve(process.argv[2] || '_output');
const katexRoot = path.dirname(require.resolve('katex/package.json'));
const katexDist = path.join(katexRoot, 'dist');

const unescape = s => s
  .replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"')
  .replace(/&#39;/g, "'").replace(/&#x27;/g, "'").replace(/&amp;/g, '&');

// Pandoc writes math as <span class="math inline">\(...\)</span> / <span class="math display">\[...\]</span>
// (plus any punctuation right after inline math, so it can't wrap onto the next line alone)
const MATH = /<span class="math (inline|display)">([\s\S]*?)<\/span>([.,;:!?)]*)/g;
// Scripts that only exist to typeset math in the browser
const MATHJAX = /\s*<script[^>]*src="[^"]*mathjax[^"]*"[^>]*><\/script>/gi;
const POLYFILL = /\s*<script[^>]*src="[^"]*polyfill[^"]*"[^>]*><\/script>/gi;

let pages = 0, equations = 0, errors = 0;

for (const rel of fs.readdirSync(outDir, { recursive: true })) {
  if (!rel.endsWith('.html')) continue;
  const file = path.join(outDir, rel);
  let html = fs.readFileSync(file, 'utf8');
  if (!html.includes('class="math ')) continue;

  html = html.replace(MATH, (whole, kind, body, punct) => {
    const tex = unescape(body).trim().replace(/^\\[([]/, '').replace(/\\[)\]]$/, '');
    equations++;
    try {
      const out = katex.renderToString(tex, { displayMode: kind === 'display', throwOnError: true, strict: 'ignore' });
      const span = `<span class="math ${kind}">${out}</span>`;
      return kind === 'inline' && punct ? `<span class="math-nowrap">${span}${punct}</span>` : span + punct;
    } catch (e) {
      errors++;
      console.error(`KaTeX could not typeset an equation in ${rel}: ${e.message.split('\n')[0]}`);
      return whole;
    }
  });

  html = html.replace(MATHJAX, '').replace(POLYFILL, '');
  const cssHref = path.relative(path.dirname(file), path.join(outDir, 'katex', 'katex.min.css')).split(path.sep).join('/');
  html = html.replace('</head>', `<link rel="stylesheet" href="${cssHref}">\n</head>`);
  fs.writeFileSync(file, html);
  pages++;
}

// Self-host KaTeX's CSS and fonts
fs.mkdirSync(path.join(outDir, 'katex'), { recursive: true });
fs.copyFileSync(path.join(katexDist, 'katex.min.css'), path.join(outDir, 'katex', 'katex.min.css'));
fs.cpSync(path.join(katexDist, 'fonts'), path.join(outDir, 'katex', 'fonts'), { recursive: true });
fs.copyFileSync(path.join(katexRoot, 'LICENSE'), path.join(outDir, 'katex', 'LICENSE'));

console.log(`Typeset ${equations} equations on ${pages} pages with KaTeX ${katex.version}; ${errors} errors.`);
if (errors > 0) process.exit(1);
