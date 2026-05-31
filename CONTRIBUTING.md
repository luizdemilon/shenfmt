# Contributing to shenfmt

Thanks for helping improve Shen tooling! shenfmt is a formatter for Mark Tarver's
[Shen](https://shenlanguage.org), written in Shen itself (see the README for the
design).

> **Provenance.** shenfmt was written by Claude (Anthropic's Claude Code, Opus 4.8)
> under Luiz de Milon's direction — AI-generated, human-directed (see the README's
> *Provenance* section). Contributions from anyone, human or AI-assisted, are welcome
> on the same terms.

## Ground rules

- **Never break the two invariants.** They are what make a formatter trustworthy,
  and CI (`nix flake check`) enforces both on the pinned `shen-sources` corpus:
  1. **Losslessness** — `parse → render` is byte-exact (the parser must keep every
     comment and token). Currently 139/139.
  2. **Idempotence** — `format(format(x)) == format(x)` for every file, under every
     preset. Currently 139/139.
  Run `nix flake check` locally before opening a PR; if you change the formatter,
  also eyeball that formatting only ever re-spaces (never drops/reorders a token).
- **The default style respects the author's line breaks.** It re-indents and
  normalizes spacing/blank-lines but does not rewrap. Keep new behavior opt-in via
  config/presets rather than changing the default's contract.
- **Keep `runtime.txt` the single source of truth** for module load order (both the
  Makefile and `flake.nix` read it). `src/entry.shen` must stay last.

## Development

Everything runs in the Nix devShell (it provides the custom `shen` image + tools):

```sh
nix develop                       # or: direnv allow
make build                        # concatenate sources -> dist/shenfmt.shen
printf '(define f X -> X)' | ./bin/shenfmt -

make test                         # round-trip + idempotence over shenfmt's own sources
make test CORPUS=/path/to/tree    # ...extended to any Shen tree
nix flake check                   # both gates over the pinned shen-sources corpus
```

`nix build .#shenfmt` builds the standalone CLI.

## Design notes

The pipeline is `lex → parse → format → render`:

- `src/lex.shen`, `src/parse.shen` — a hand-rolled, comment-preserving lexer and
  recursive-descent parser producing a concrete syntax tree. Shen's built-in reader
  is lossy (it drops comments), so it can't be reused; `tree-sitter-shen`'s grammar
  is the token spec and its pinned corpus is the regression oracle.
- `src/doc.shen` — a strict (Lindig) Wadler pretty-printer with column-relative
  alignment.
- `src/format.shen` (style rules), `src/config.shen` (`.shenfmt` + presets),
  `src/survey.shen` (style detection), `src/highlight.shen` (ANSI), `src/cli.shen`.

Gotcha: a handful of short names are reserved S41 kernel functions and abort the
load if redefined (hit so far: `nl`, `run`, `sum`, `variable?`). If every command
suddenly fails identically, suspect a new define shadowing one of these.

## Commit / PR

- Keep the gates green (`nix flake check`) and describe what you changed and why.
- Commits are co-authored per the Provenance terms.
