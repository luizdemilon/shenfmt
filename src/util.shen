\\ src/util.shen
\\
\\ Small list/string utilities. Kept dependency-free and written against Shen
\\ primitives (@s, pos, tlstr, string->n, n->string). shenfmt is self-contained
\\ over the kernel (no Shen Standard Library loaded), so these are defined here.

\\ --- list helpers ---

(define filter
  _ [] -> []
  F [X | Xs] -> (if (F X) [X | (filter F Xs)] (filter F Xs)))

(define mem?
  _ [] -> false
  X [X | _] -> true
  X [_ | Ys] -> (mem? X Ys))

(define dedup
  L -> (dedup-h L []))

(define dedup-h
  [] _ -> []
  [X | Xs] Seen -> (if (mem? X Seen)
                       (dedup-h Xs Seen)
                       [X | (dedup-h Xs [X | Seen])]))

(define concat-lists
  [] -> []
  [L | Ls] -> (append L (concat-lists Ls)))

(define mapcat
  _ [] -> []
  F [X | Xs] -> (append (F X) (mapcat F Xs)))

(define last
  [X] -> X
  [_ | Xs] -> (last Xs))

(define take
  0 _ -> []
  _ [] -> []
  N [X | Xs] -> [X | (take (- N 1) Xs)])

(define drop
  0 L -> L
  _ [] -> []
  N [_ | Xs] -> (drop (- N 1) Xs))

\\ --- char/string helpers ---

\\ line feed as a string (kernel reserves `nl`, hence `lf`)
(define lf
  -> (n->string 10))

\\ O(n) via the host primitive — the tlstr-based version is O(n^2) in allocation
\\ and exhausts the heap on multi-KB sources (the lexer explodes whole files).
(define str-explode
  S -> (shenfmt.explode S))

(define str-implode
  [] -> ""
  [C | Cs] -> (@s C (str-implode Cs)))

(define str-reverse
  S -> (str-implode (reverse (str-explode S))))

(define str-length
  S -> (shenfmt.strlen S))

(define whitespace?
  C -> (mem? C [" " (n->string 9) (n->string 13) (n->string 10)]))

(define ltrim
  "" -> ""
  S -> (if (whitespace? (pos S 0)) (ltrim (tlstr S)) S))

(define rtrim
  S -> (str-reverse (ltrim (str-reverse S))))

(define trim
  S -> (rtrim (ltrim S)))

(define lower-char
  C -> (let N (string->n C)
         (if (and (>= N 65) (<= N 90)) (n->string (+ N 32)) C)))

(define lower
  S -> (str-implode (map (function lower-char) (str-explode S))))

(define starts-with?
  "" _ -> true
  _ "" -> false
  P S -> (if (= (pos P 0) (pos S 0)) (starts-with? (tlstr P) (tlstr S)) false))

(define contains?
  Sub S -> (cond ((starts-with? Sub S) true)
                 ((= S "") false)
                 (true (contains? Sub (tlstr S)))))

\\ Split string S on single-character delimiter Delim into a list of pieces.
(define split-str
  Delim S -> (split-h Delim (str-explode S) ""))

(define split-h
  _ [] Acc -> [Acc]
  Delim [C | Cs] Acc -> (if (= C Delim)
                            [Acc | (split-h Delim Cs "")]
                            (split-h Delim Cs (@s Acc C))))

\\ Split on the FIRST occurrence of Delim: returns [before after].
(define split-first
  Delim S -> (split-first-h Delim (str-explode S) ""))

(define split-first-h
  _ [] Acc -> [Acc ""]
  Delim [C | Cs] Acc -> (if (= C Delim)
                            [Acc (str-implode Cs)]
                            (split-first-h Delim Cs (@s Acc C))))

(define lines
  S -> (split-str (n->string 10) S))

(define string-join
  _ [] -> ""
  _ [X] -> X
  Sep [X | Xs] -> (@s X (@s Sep (string-join Sep Xs))))

\\ Repeat string S N times.
(define str-repeat
  0 _ -> ""
  N S -> (@s S (str-repeat (- N 1) S)))
