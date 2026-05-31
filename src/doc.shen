\\ src/doc.shen
\\
\\ A pretty-printer in the STRICT formulation of Lindig, "Strictly Pretty" (2000)
\\ — the eager variant of Wadler's algorithm, which suits Shen (strict) far
\\ better than the lazy original. Extended with column-relative alignment, which
\\ Lisp indentation needs (continuation lines indent relative to the column where
\\ their form opened, not to a structural depth).
\\
\\ A document (Doc) is one of these tagged lists:
\\   [dnil]            empty
\\   [dtext S]         literal text, contains no newline
\\   [dcat A B]        concatenation
\\   [dnest I A]       indent A's line-breaks by +I (relative)
\\   [dalign A]        indent A's line-breaks to the CURRENT column
\\   [daligno N A]     indent A's line-breaks to the current column + N
\\   [dnl N]           a hard line break: N newlines (N-1 blank lines) then indent
\\   [dbreak S]        a soft break: S when its group is flat, newline when broken
\\   [dgroup A]        try A flat (one line) if it fits, else broken
\\
\\ The default ("respect author line breaks") formatter uses only dtext / dcat /
\\ dalign(o) / dnl — no groups — so rendering is a deterministic re-indent. The
\\ group/break machinery is here for the width-aware presets (M3).

(define dnil -> [dnil])
(define dtext S -> [dtext S])
(define dcat A B -> [dcat A B])
(define dnest I A -> [dnest I A])
(define dalign A -> [dalign A])
(define daligno N A -> [daligno N A])
(define dnl N -> [dnl N])
(define dbreak S -> [dbreak S])
(define dgroup A -> [dgroup A])

\\ sugar
(define dhard -> [dnl 1])          \\ a plain newline
(define dblank -> [dnl 2])         \\ a blank line then a newline
(define dline -> [dbreak " "])     \\ flat: space ; broken: newline
(define dsoft -> [dbreak ""])      \\ flat: nothing; broken: newline

(define dconcat
  [] -> (dnil)
  [D] -> D
  [D | Ds] -> (dcat D (dconcat Ds)))

\\ --- fit test (used only by dgroup): does the flat content fit in W columns? ---
(define dfits
  W _ -> false where (< W 0)
  _ [] -> true
  W [[I M [dnil]] | Z] -> (dfits W Z)
  W [[I M [dcat A B]] | Z] -> (dfits W [[I M A] [I M B] | Z])
  W [[I M [dnest J A]] | Z] -> (dfits W [[(+ I J) M A] | Z])
  W [[I M [dalign A]] | Z] -> (dfits W [[I M A] | Z])
  W [[I M [daligno N A]] | Z] -> (dfits W [[I M A] | Z])
  W [[I M [dtext S]] | Z] -> (dfits (- W (str-length S)) Z)
  W [[I flat [dbreak S]] | Z] -> (dfits (- W (str-length S)) Z)
  W [[I break [dbreak S]] | Z] -> true
  W [[I M [dnl N]] | Z] -> false
  W [[I M [dgroup A]] | Z] -> (dfits W [[I flat A] | Z]))

\\ --- output sink: the renderer collects pieces, joined once into a string, so
\\ -w / --check can obtain the formatted text (not just write to stdout) ---
(define sink-reset
  -> (set shenfmt-sink []))

(define emit-piece
  S -> (set shenfmt-sink [S | (value shenfmt-sink)]))

(define sink-string
  -> (shenfmt.concat (reverse (value shenfmt-sink))))

\\ Render a document to a string at width W.
(define render-doc
  W D -> (do (sink-reset)
             (do (demit W 0 [[0 break D]])
                 (sink-string))))

(define demit
  _ _ [] -> true
  W K [[I M [dnil]] | Z] -> (demit W K Z)
  W K [[I M [dcat A B]] | Z] -> (demit W K [[I M A] [I M B] | Z])
  W K [[I M [dnest J A]] | Z] -> (demit W K [[(+ I J) M A] | Z])
  W K [[I M [dalign A]] | Z] -> (demit W K [[K M A] | Z])
  W K [[I M [daligno N A]] | Z] -> (demit W K [[(+ K N) M A] | Z])
  W K [[I M [dtext S]] | Z] -> (do (emit-piece S) (demit W (+ K (str-length S)) Z))
  W K [[I flat [dbreak S]] | Z] -> (do (emit-piece S) (demit W (+ K (str-length S)) Z))
  W K [[I break [dbreak S]] | Z] -> (do (emit-newlines 1 I) (demit W I Z))
  W K [[I M [dnl N]] | Z] -> (do (emit-newlines N I) (demit W I Z))
  W K [[I M [dgroup A]] | Z] -> (if (dfits (- W K) [[I flat A] | Z])
                                    (demit W K [[I flat A] | Z])
                                    (demit W K [[I break A] | Z])))

\\ emit N newlines (N-1 of them blank, i.e. no indent) then indent the last to I
(define emit-newlines
  1 I -> (do (emit-piece (lf)) (emit-piece (str-repeat I " ")))
  N I -> (do (emit-piece (lf)) (emit-newlines (- N 1) I)))

(set shenfmt-sink [])
