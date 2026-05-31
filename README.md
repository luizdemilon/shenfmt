# shenfmt

A configurable code **formatter** and **style-detector** for the
[Shen](https://shenlanguage.org) language — `gofmt`/`rustfmt` in spirit, but for
a Lisp with no single community style yet. Written in Shen itself (S41 kernel on
SBCL).

Two verbs share one lossless, comment-preserving front-end:

- **`fmt`** (default) — *write* a style. Reformat `.shen` source; preserves
  comments; idempotent.
- **`survey`** — *read* a style. Detect the style already present in code, emit a
  matching `.shenfmt`, or classify it against the presets.

Verified on the pinned `shen-sources` corpus (139 files), enforced by
`nix flake check`: **139/139 byte-exact round-trip** (the parser is lossless),
**139/139 idempotent** (`format∘format == format`), **139/139 semantic-preserving**
(formatting only ever re-spaces — it never loses, adds, or reorders a token).

## Build & run

Everything runs in the Nix devShell (provides the custom `shen` image + tools):

```sh
nix develop                  # or: direnv allow
make build                   # concatenate sources -> dist/shenfmt.shen
printf '(define f X -> X)' | ./bin/shenfmt -
```

`nix build .#shenfmt` builds the standalone `shenfmt` command
(`result/bin/shenfmt`); `nix build .#shen-shenfmt` builds just the underlying Shen
runtime image. The flake targets darwin and linux.

## Install

```sh
nix run github:luizdemilon/shenfmt -- --help     # run without installing
nix profile install github:luizdemilon/shenfmt   # install the `shenfmt` command
```

## Usage

```
shenfmt [options] [file ...]            format (stdout)
shenfmt -w file ...                     format in place
shenfmt --check file ...                exit 1 and list files that aren't formatted
shenfmt highlight file ...              syntax-highlight (ANSI) as-is (no reformat)
shenfmt survey [options] [file ...]     detect the style of existing code
```

With no files (or `-`) shenfmt reads stdin and writes stdout (formatting to
stdout only; `-w` and `--check` operate on named files).

**Format options:** `--style NAME` (`compact` default · `tight` · `airy`),
`--indent N` (body indent, default 2), `--max-blank N` (max blank lines kept,
default 1), `--config PATH` (a `.shenfmt` file), `--color` (ANSI-highlight stdout
output). `--width N` is reserved for future width-aware presets and has no effect
on the default style.

**Survey:** `--emit-config` (print a `.shenfmt` matching the dominant style),
`--classify` (nearest preset), `--format sexpr` (machine-readable per-file).

```sh
shenfmt survey src/*.shen                 # per-file report + aggregate
shenfmt survey --emit-config . > .shenfmt # adopt your existing style
```

## Demo

```sh
make demo            # colorized before/after + detected style, in the terminal
```

`make demo` formats a deliberately messy `demo/sample.shen` and prints the
before/after with ANSI syntax highlighting, then the detected style. The
highlighting reuses the lexer's own token classification (`src/highlight.shen`),
so `shenfmt --color file` works on its own too.

## The default style

*Respect author line breaks*: shenfmt keeps the newlines you wrote and only
normalizes the rest —

- indentation: `( )` forms indent **+2 from the open paren** (per-head
  overridable); `[ ]` lists align continuation under the first element;
- one space between tokens (collapses runs; de-aligns hand-aligned `->`);
- blank-line runs collapsed to one; trailing whitespace stripped; one final
  newline.

```shen
;; before                              ;; after
(define member                        (define member
    _   []        -> false              _ [] -> false
    X [X | _] -> true          →        X [X | _] -> true
        X [_|Xs] -> (member X Xs))      X [_ | Xs] -> (member X Xs))
```

Because output line-breaks come from the input, formatting is a deterministic
re-indent and is idempotent. (A width-aware reflow mode and arrow-column
alignment are possible future presets — the pretty-printer already supports
groups and column alignment.)

## Configuration

A `.shenfmt` file is plain Shen s-exprs:

```shen
(indent 2)
(max-blank 1)
(indent-rule do 4)     \\ per-head body-indent override
(style compact)
```

## Design

- **Front-end** (`src/lex.shen`, `src/parse.shen`): a hand-rolled,
  comment-preserving lexer + recursive-descent parser producing a concrete syntax
  tree. Shen's built-in reader is lossy (drops comments), so it can't be reused;
  `tree-sitter-shen`'s grammar is the token spec and its pinned `shen-sources`
  corpus is the regression oracle.
- **Back-end** (`src/doc.shen`): a strict (Lindig) Wadler pretty-printer with
  column-relative alignment.
- **Formatter** (`src/format.shen`) + **config** (`src/config.shen`) +
  **detector** (`src/survey.shen`).
- **Runtime/host** (`host/host.lsp`, `host/host.shen`): byte-exact I/O baked into
  a custom S41-on-SBCL image (the Shen kernel + a Common Lisp host layer).

## Layout

```
host/host.lsp    CL host layer (byte-exact I/O + image toplevel)
host/host.shen   Shen wrappers (slurp/read-stdin/spit/emit/cli-args/cli-exit)
src/util.shen    list/string helpers
src/config.shen  config + .shenfmt parsing + presets
src/lex.shen     tokenizer (comments + ws preserved)
src/parse.shen   tokens -> CST + identity renderer
src/doc.shen     Wadler/Lindig pretty-printer
src/format.shen  CST -> Doc (the style rules)
src/highlight.shen  ANSI syntax highlighting (reuses the lexer's classes)
src/survey.shen  style detection
src/cli.shen     command dispatch (fmt | highlight | survey)
src/entry.shen   (shenfmt-main (cli-args))  -- concatenated last
nix/shen-shenfmt.nix, flake.nix, Makefile, bin/shenfmt, test/, demo/
```

## Tests

```sh
make test                       # round-trip + idempotence over shenfmt's own sources
make test CORPUS=<dir>          # ...extended to any Shen tree
nix flake check                 # both gates over the pinned shen-sources corpus
```

## Provenance

shenfmt — the lexer, parser, pretty-printer, formatter, style detector, syntax
highlighter, and documentation — was **written by Claude** (Anthropic's
[Claude Code](https://claude.com/claude-code), model Opus 4.8). **Luiz de Milon**
directed the work: scoped the project, chose the design (the default "respect
author line breaks" style, and the reuse of an S41-on-SBCL runtime pattern and
the [tree-sitter-shen](https://github.com/luizdemilon/tree-sitter-shen)
grammar as token spec and corpus oracle), reviewed and validated the output
against the official Shen sources, and maintains it. In short, the code is
AI-generated and human-directed; commits are co-authored accordingly.

## License

BSD-3-Clause — see [LICENSE](LICENSE). (Consistent with Shen itself, which is
BSD-licensed.)
