\\ src/survey.shen
\\
\\ `shenfmt survey` — the analytical dual of formatting: read the style already
\\ present in code instead of imposing one. Works at the surface (line) level, so
\\ it reports what an author actually did:
\\   indent     unit of indentation (GCD of leading-space counts; 1 = mixed)
\\   max-blank  longest run of consecutive blank lines
\\   arrows     how many clause lines column-pad before -> (i.e. arrow alignment)
\\   width      longest line
\\
\\   shenfmt survey [file ...]            per-file report + aggregate
\\   shenfmt survey --emit-config [...]   a .shenfmt matching the dominant style
\\   shenfmt survey --classify [...]      the nearest preset name
\\   shenfmt survey --format sexpr [...]  machine-readable per-file records

(define imax A B -> (if (> A B) A B))
(define imod A B -> (if (< A B) A (imod (- A B) B)))
(define igcd A 0 -> A
            A B -> (igcd B (imod A B)))

(define igcd-list
  [] -> 0
  [X] -> X
  [X | Xs] -> (igcd X (igcd-list Xs)))

(define max-list
  [] -> 0
  [X | Xs] -> (imax X (max-list Xs)))

(define snd-of [_ X] -> X)

\\ --- per-line metrics ---
(define blank-line?
  L -> (= (trim L) ""))

(define nonblank-lines
  Text -> (filter (/. L (not (blank-line? L))) (lines Text)))

(define leading-spaces
  S -> (lead-h S 0))

(define lead-h
  "" N -> N
  S N -> (if (= (pos S 0) " ") (lead-h (tlstr S) (+ N 1)) N))

\\ indentation unit: the most common positive step in indentation between
\\ consecutive non-blank lines (robust to the occasional hand-aligned outlier,
\\ unlike a GCD, which any odd indent collapses to 1). 2 if none.
(define detect-indent
  Text -> (let Steps (filter (/. D (> D 0))
                       (deltas (map (function leading-spaces) (nonblank-lines Text))))
            (if (empty? Steps) 2 (mode-of Steps))))

(define deltas
  [] -> []
  [_] -> []
  [A B | R] -> [(- B A) | (deltas [B | R])])

\\ longest run of consecutive blank lines
(define max-blank-run
  Text -> (mbr (map (function blank-line?) (lines Text)) 0 0))

(define mbr
  [] Cur Best -> (imax Cur Best)
  [true | R] Cur Best -> (mbr R (+ Cur 1) Best)
  [false | R] Cur Best -> (mbr R 0 (imax Cur Best)))

\\ arrow alignment: clause lines, and how many column-pad (2+ spaces) before ->
(define n-arrow-lines
  Text -> (length (filter (/. L (contains? " -> " L)) (lines Text))))

(define n-arrow-padded
  Text -> (length (filter (/. L (contains? "  -> " L)) (lines Text))))

(define max-width
  Text -> (max-list (map (function str-length) (lines Text))))

\\ a style record (assoc) for one source text
(define analyze
  Text -> [[indent (detect-indent Text)]
           [max-blank (max-blank-run Text)]
           [arrow-lines (n-arrow-lines Text)]
           [arrow-padded (n-arrow-padded Text)]
           [width (max-width Text)]])

(define aligned?
  A -> (and (> (assoc-get arrow-lines A 0) 0)
            (> (* 2 (assoc-get arrow-padded A 0)) (assoc-get arrow-lines A 0))))

\\ --- argument parsing ---
(define survey-main
  Args -> (sv Args [] human normal))

(define sv
  [] Files Fmt Mode -> (do-survey (gather-inputs (reverse Files)) Fmt Mode)
  ["--emit-config" | R] Files Fmt _ -> (sv R Files Fmt emit-config)
  ["--classify" | R] Files Fmt _ -> (sv R Files Fmt classify)
  ["--format" X | R] Files _ Mode -> (sv R Files (intern X) Mode)
  [F | R] Files Fmt Mode -> (sv R [F | Files] Fmt Mode))

(define gather-inputs
  [] -> [["(stdin)" (read-stdin)]]
  ["-"] -> [["(stdin)" (read-stdin)]]
  Files -> (map (/. F [F (slurp F)]) Files))

(define do-survey
  Inputs human normal -> (report-human Inputs)
  Inputs sexpr normal -> (report-sexpr Inputs)
  Inputs _ emit-config -> (emit-config-of Inputs)
  Inputs _ classify -> (classify-of Inputs))

\\ --- human report ---
(define report-human
  Inputs -> (do (map (function report-one) Inputs) (report-aggregate Inputs)))

(define report-one
  [Path Text] -> (let A (analyze Text)
                   (emit (@s (string-join " "
                     [(@s Path ":")
                      (@s "indent=" (str (assoc-get indent A 2)))
                      (@s "max-blank=" (str (assoc-get max-blank A 0)))
                      (@s "arrows=" (@s (str (assoc-get arrow-padded A 0))
                                        (@s "/" (str (assoc-get arrow-lines A 0)))))
                      (@s "align=" (if (aligned? A) "yes" "no"))
                      (@s "width=" (str (assoc-get width A 0)))])
                     (lf)))))

(define report-aggregate
  Inputs -> (let Texts (map (function snd-of) Inputs)
              (emit (string-join (lf)
                ["== aggregate =="
                 (@s "files: " (str (length Inputs)))
                 (@s "dominant indent: " (@s (str (agg-indent Texts)) " spaces"))
                 (@s "typical blank lines: " (str (mode-of (map (function max-blank-run) Texts))))
                 (@s "arrow alignment: " (if (agg-aligned? Texts) "aligned" "single-space"))
                 ""]))))

\\ --- aggregate helpers ---
(define agg-indent
  Texts -> (mode-of (map (function detect-indent) Texts)))

(define agg-aligned?
  Texts -> (> (* 2 (isum (map (function n-arrow-padded) Texts)))
              (isum (map (function n-arrow-lines) Texts))))

(define isum
  [] -> 0
  [X | Xs] -> (+ X (isum Xs)))

(define tally
  X L -> (length (filter (/. Y (= Y X)) L)))

(define mode-of
  [] -> 2
  Xs -> (mode-h Xs Xs 0 0))

(define mode-h
  [] _ Best _ -> Best
  [X | Xs] All Best BestN -> (let N (tally X All)
                               (if (> N BestN)
                                   (mode-h Xs All X N)
                                   (mode-h Xs All Best BestN))))

\\ --- sexpr report (machine-readable) ---
(define report-sexpr
  Inputs -> (do (map (function sexpr-one) Inputs) done))

(define sexpr-one
  [Path Text] -> (let A (analyze Text)
                   (emit (@s (string-join " "
                     ["(file"
                      (@s (dq) (@s Path (dq)))
                      (@s "(indent " (@s (str (assoc-get indent A 2)) ")"))
                      (@s "(max-blank " (@s (str (assoc-get max-blank A 0)) ")"))
                      (@s "(arrows " (@s (str (assoc-get arrow-padded A 0))
                                      (@s " " (@s (str (assoc-get arrow-lines A 0)) ")"))))
                      (@s "(width " (@s (str (assoc-get width A 0)) "))"))])
                     (lf)))))

\\ --- emit a .shenfmt matching the dominant style ---
(define emit-config-of
  Inputs -> (let Texts (map (function snd-of) Inputs)
              (emit (string-join (lf)
                [(@s "(indent " (@s (str (agg-indent Texts)) ")"))
                 (@s "(max-blank " (@s (str (mode-of (map (function max-blank-run) Texts))) ")"))
                 ""]))))

\\ --- classify against the presets ---
(define classify-of
  Inputs -> (let Texts (map (function snd-of) Inputs)
              (emit (@s (preset-name (mode-of (map (function max-blank-run) Texts))) (lf)))))

(define preset-name
  0 -> "tight"
  1 -> "compact"
  _ -> "airy")
