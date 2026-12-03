# Willie's Math Paper

The math behind `/lab/willies`, laid out as a paper and built offline to PDF.
The site does not serve it.
Code is cited by module and function under `lib/fugue/willies/`.

| File | Shows |
|---|---|
| [`math.md`](math.md) | The game, how regret is scored, each gambler's rule, and simulated results |
| `math.yaml` | The paper's journal layout: abstract, fonts, running heads, line numbers |
| `keep-tables.lua` | A pandoc filter that keeps each table on one page |
| `figures/` | The figures as pgfplots sources, their compiled PDFs, and the simulation CSVs under `data/` |

## Building the Paper

All three steps run from the repo root.
Rerun the first two only when the simulation or a figure changes.

Write the simulation CSVs (2,000 nights per scenario, under a minute):

```bash
mix run --no-start dev/willies/simulate.exs docs/reference/internal/willies/figures/data
```

Compile the figures, keeping LaTeX's auxiliary files out of the tree:

```bash
latexmk -xelatex -silent -outdir=docs/reference/internal/willies/figures -auxdir=/tmp/willies-figures \
  docs/reference/internal/willies/figures/regret.tex docs/reference/internal/willies/figures/regret-shift.tex \
  docs/reference/internal/willies/figures/regret-long.tex docs/reference/internal/willies/figures/contributions.tex \
  docs/reference/internal/willies/figures/sweeps.tex docs/reference/internal/willies/figures/posterior.tex \
  docs/reference/internal/willies/figures/bonus.tex
```

Render the paper:

```bash
pandoc docs/reference/internal/willies/math.md --metadata-file=docs/reference/internal/willies/math.yaml \
  --lua-filter=docs/reference/internal/willies/keep-tables.lua --resource-path=docs/reference/internal/willies \
  --shift-heading-level-by=-1 --pdf-engine=xelatex -o docs/html/reference/internal/willies/math.pdf
```
