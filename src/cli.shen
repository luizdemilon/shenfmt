\\ src/cli.shen
\\
\\ Command-line interface.
\\   shenfmt [options] [file ...]           format (stdout, or -w in place, or --check)
\\   shenfmt highlight [file ...]           syntax-highlight (ANSI) as-is (no formatting)
\\   shenfmt survey [options] [file ...]    detect style (see src/survey.shen)
\\   shenfmt __identity FILE                render the CST verbatim (round-trip gate)

(define shenfmt-main
  ["__identity" F] -> (render-cst (parse-string (slurp F)))
  ["highlight" | Rest] -> (highlight-main Rest)
  ["survey" | Rest] -> (survey-main Rest)
  Args -> (run-cli (parse-args Args)))

\\ --- argument parsing: -> [Action Files Config] ---
\\ Action is one of: stdout | write | check | help.
(define parse-args
  Args -> (pa Args stdout [] (cfg-default)))

(define pa
  [] Action Files Cfg -> [Action (reverse Files) Cfg]
  ["-w" | R] _ Files Cfg -> (pa R write Files Cfg)
  ["--write" | R] _ Files Cfg -> (pa R write Files Cfg)
  ["-c" | R] _ Files Cfg -> (pa R check Files Cfg)
  ["--check" | R] _ Files Cfg -> (pa R check Files Cfg)
  ["-h" | R] _ Files Cfg -> [help Files Cfg]
  ["--help" | R] _ Files Cfg -> [help Files Cfg]
  ["--color" | R] A Files Cfg -> (pa R A Files (assoc-put paint ansi Cfg))
  ["--style" Name | R] A Files Cfg -> (pa R A Files (preset (intern Name)))
  ["--indent" N | R] A Files Cfg -> (pa R A Files (assoc-put default-indent (str->int N) Cfg))
  ["--max-blank" N | R] A Files Cfg -> (pa R A Files (assoc-put max-blank (str->int N) Cfg))
  ["--width" N | R] A Files Cfg -> (pa R A Files (assoc-put width (str->int N) Cfg))
  ["--config" P | R] A Files Cfg -> (pa R A Files (load-shenfmt P))
  [F | R] A Files Cfg -> (bad-option F) where (flag-like? F)
  [F | R] A Files Cfg -> (pa R A [F | Files] Cfg))

\\ a token that looks like an option (starts with '-' but isn't the stdin '-')
(define flag-like?
  F -> (and (starts-with? "-" F) (not (= F "-"))))

(define bad-option
  F -> (do (emit-err (@s "shenfmt: unrecognized or incomplete option: " (@s F (lf))))
           (cli-exit 2)))

(define run-cli
  [help _ _] -> (show-help)
  [Action Files Cfg] -> (do (set-config Cfg) (run-action Action Files)))

(define run-action
  stdout Files -> (run-stdout Files)
  write Files -> (run-write Files)
  check Files -> (run-check Files))

\\ stdout (default) — highlighting (if any) applies only here, never to files.
(define run-stdout
  [] -> (emit (paint-out (fmt-string (read-stdin))))
  Files -> (do (map (function emit-fmt-file) Files) done))

(define emit-fmt-file
  "-" -> (emit (paint-out (fmt-string (read-stdin))))
  F -> (emit (paint-out (fmt-string (slurp F)))))

(define paint-out
  S -> (paint-with (assoc-get paint (current-config) none) S))

\\ in-place (-w): rewrite only files that change (never highlighted)
(define run-write
  Files -> (do (map (function write-one) Files) done))

(define write-one
  F -> (let Orig (slurp F)
         (let New (fmt-string Orig)
           (if (= Orig New) done (spit F New)))))

\\ check (-c): list files that are not formatted; exit 1 if any
(define run-check
  Files -> (report-check (filter (function unformatted?) Files)))

(define unformatted?
  F -> (let Orig (slurp F) (not (= Orig (fmt-string Orig)))))

(define report-check
  [] -> done
  Bad -> (do (map (/. F (emit (@s F (lf)))) Bad) (cli-exit 1)))

\\ --- highlight verb: colorize source as-is (no reformat) ---
(define highlight-main
  Args -> (hl-run Args ansi []))

(define hl-run
  [] Paint Files -> (hl-emit (reverse Files) Paint)
  ["--color" | R] _ Files -> (hl-run R ansi Files)
  ["--ansi" | R] _ Files -> (hl-run R ansi Files)
  [F | R] Paint Files -> (hl-run R Paint [F | Files]))

(define hl-emit
  [] Paint -> (emit (paint-with Paint (read-stdin)))
  Files Paint -> (do (map (/. F (emit (paint-with Paint (hl-read F)))) Files) done))

(define hl-read
  "-" -> (read-stdin)
  F -> (slurp F))

(define show-help
  -> (emit (string-join (lf)
       ["shenfmt - a configurable formatter and style-detector for Shen"
        ""
        "usage: shenfmt [options] [file ...]"
        "       shenfmt highlight [file ...]"
        "       shenfmt survey [options] [file ...]"
        ""
        "With no files (or '-') shenfmt reads stdin and writes stdout (formatting"
        "to stdout only; -w and --check need real files)."
        ""
        "options:"
        "  -w, --write       format files in place"
        "  -c, --check       exit 1 and list files that are not formatted"
        "  --color           syntax-highlight stdout output (ANSI)"
        "  --style NAME      preset: compact (default) | tight | airy"
        "  --indent N        body indent for ( ) forms (default 2)"
        "  --max-blank N     max consecutive blank lines kept (default 1)"
        "  --width N         line width (reserved; for future width-aware presets)"
        "  --config PATH     load a .shenfmt config file"
        "  -h, --help        this message"
        ""
        "highlight colorizes source as-is; survey detects its style."
        ""])))
