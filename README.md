# mthroolin.github.io

Personal website of Michael Throolin, built with Jekyll and deployed to GitHub Pages
by GitHub Actions (`.github/workflows/jekyll.yml`) on every push to `master`.

## Pages

- `index.md`: About
- `cv.md`: Curriculum Vitae
- `documents.md`: Work Samples. Each sample opens on its own page (`_layouts/embed.html`), with a link back to Work Samples.
  and also has its own page in `documents/<name>.md`, which uses `_layouts/embed.html`
  (PDFs open in a self-hosted copy of the PDF.js viewer in `assets/pdfjs/`; see its `VERSION.md`).

To add a work sample: put the PDF (or HTML) in `documents/`, copy one of the
`documents/<name>.md` pages and point its `pdf:` (or `html:`) at the file, then
link `/documents/<name>/` from `documents.md`.

## Selected Solutions to Boos and Stefanski

The book's source is in `documents/BoosStefanskiQMD/` (Quarto + R). Do not render it
locally: on every push, GitHub Actions renders the HTML book and the PDF into
`documents/BoosStefanski/` (which is not committed) and publishes them at
`/documents/boos-stefanski/`.

Write each problem as

```
## 3.6

Problem statement ...

Solution:

Worked solution ...

### a.

Part statement ...

Solution:

Part solution ...
```

`solutions-manual.lua` turns this into the solutions-manual layout (problem headings,
shaded statement boxes, (a)/(b) labels, end marks). R packages used in the chapters'
R chunks are installed automatically.

## Credits

The site theme is adapted from [Jekyll Academic](https://github.com/ncsu-libraries/jekyll-academic)
(NC State University Libraries), itself based on Michael Rose's Minimal Mistakes; see `LICENSE`.
