\\ src/config.shen
\\
\\ Configuration: a small assoc list held in a global, plus a parser for .shenfmt
\\ files. Shen is a Lisp with no single community style yet, so the formatter is
\\ tunable rather than canonical. Knobs:
\\   default-indent  body indent for ( ) forms (default 2)
\\   max-blank       max consecutive blank lines kept (default 1)
\\   width           line width (for width-aware presets; default 80)
\\   indents         per-head-symbol body-indent overrides (assoc text -> int)
\\
\\ A .shenfmt file is plain Shen s-exprs, parsed with shenfmt's own parser (NOT
\\ the kernel reader, which wraps the form heads — see load-shenfmt below):
\\   (indent 2)            (max-blank 1)      (width 100)
\\   (indent-rule do 4)    (style compact)

(define assoc-get
  _ [] D -> D
  K [[K V] | _] _ -> V
  K [_ | R] D -> (assoc-get K R D))

(define assoc-put
  K V Cfg -> [[K V] | (assoc-del K Cfg)])

(define assoc-del
  _ [] -> []
  K [[K _] | R] -> (assoc-del K R)
  K [P | R] -> [P | (assoc-del K R)])

(define cfg-default
  -> [[default-indent 2] [max-blank 1] [width 80] [indents []]])

\\ Named presets — bundles of knobs. compact is the default ("respect author line
\\ breaks", single space). tight/airy vary only the blank-line policy.
(define preset
  compact -> (cfg-default)
  tight -> (assoc-put max-blank 0 (cfg-default))
  airy -> (assoc-put max-blank 2 (cfg-default))
  _ -> (cfg-default))

\\ --- the current (global) config ---
(define set-config
  Cfg -> (set shenfmt-config Cfg))

(define current-config
  -> (value shenfmt-config))

(define cfg-int
  Key -> (assoc-get Key (current-config) (assoc-get Key (cfg-default) 0)))

(define cfg-indents
  -> (assoc-get indents (current-config) []))

\\ body indent for a ( ) form headed by symbol text Head (default if no rule)
(define head-indent
  Head -> (assoc-get Head (cfg-indents) (cfg-int default-indent)))

\\ --- .shenfmt parsing ---
\\ Parse the config with shenfmt's OWN parser, not the kernel reader: with the
\\ stdlib unloaded, (read-file ...) reads (indent 6) as [[fn indent] 6] (the head
\\ is taken as an operator), which no pattern here would match. Our parser yields
\\ the literal token text, which we interpret directly.
(define load-shenfmt
  Path -> (config-from-cst (trap-error (parse-string (slurp Path)) (/. E []))
                           (cfg-default)))

(define config-from-cst
  [] Cfg -> Cfg
  [N | Ns] Cfg -> (config-from-cst Ns (apply-form N Cfg)))

(define apply-form
  [node _ Children _] Cfg -> (apply-words (form-words Children) Cfg)
  _ Cfg -> Cfg)

\\ the atom tokens of a form, in order (whitespace/comments/nested forms skipped)
(define form-words
  [] -> []
  [[atom T] | R] -> [T | (form-words R)]
  [_ | R] -> (form-words R))

(define apply-words
  ["indent" N] Cfg -> (assoc-put default-indent (str->int N) Cfg)
  ["max-blank" N] Cfg -> (assoc-put max-blank (str->int N) Cfg)
  ["width" N] Cfg -> (assoc-put width (str->int N) Cfg)
  ["indent-rule" H N] Cfg -> (cfg-add-indent H (str->int N) Cfg)
  ["style" Name] Cfg -> (preset (intern Name))
  _ Cfg -> Cfg)

(define cfg-add-indent
  H N Cfg -> (assoc-put indents (assoc-put H N (assoc-get indents Cfg [])) Cfg))

\\ parse a non-negative integer string (for CLI flags)
(define str->int
  S -> (digits->int (str-explode S) 0))

(define digits->int
  [] Acc -> Acc
  [D | Ds] Acc -> (digits->int Ds (+ (* Acc 10) (- (string->n D) 48))))

\\ initialise the global so accessors are always safe
(set shenfmt-config (cfg-default))
