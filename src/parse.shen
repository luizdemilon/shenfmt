\\ src/parse.shen
\\
\\ Token stream -> concrete syntax tree (CST), plus the identity renderer that
\\ reproduces the original source from the CST. The CST keeps EVERYTHING —
\\ whitespace and comments are ordinary nodes interspersed with code — so the
\\ render is byte-exact (the M1 round-trip gate).
\\
\\ A node is either:
\\   a leaf token        [Kind Text]                  (ws/comment/atom/str/cbar/brace)
\\   a bracketed list    [node OpenTok Children CloseTok]
\\ where Children is a list of nodes and CloseTok is [] when the list is
\\ unterminated at EOF. Only ( ) and [ ] nest; lone { } stay leaf tokens (their
\\ structural meaning as type-signature delimiters is a formatter-layer concern).

\\ --- tiny pair helpers (parse-children returns (nodes . rest-tokens)) ---
(define mkp A B -> [A B])
(define p-fst [A _] -> A)
(define p-snd [_ B] -> B)

\\ --- token accessors / predicates ---
(define tok-kind [K _] -> K)
(define tok-text [_ T] -> T)

(define tok-text-or-empty
  [] -> ""
  T -> (tok-text T))

(define open-bracket?
  T -> (mem? (tok-kind T) [lparen lbrack]))

(define close-bracket?
  T -> (mem? (tok-kind T) [rparen rbrack]))

(define close-of
  [] -> []
  [C | _] -> C)

(define rest-after-close
  [] -> []
  [_ | R] -> R)

\\ --- parser ---
(define parse
  Toks -> (parse-all Toks []))

\\ Top level: consume ALL tokens. A close bracket with no matching open is kept
\\ as a leaf (so nothing is ever dropped — round-trip stays total).
(define parse-all
  [] Acc -> (reverse Acc)
  [T | Ts] Acc -> (if (open-bracket? T)
                      (let R (parse-children Ts [])
                        (parse-all (rest-after-close (p-snd R))
                                   [[node T (p-fst R) (close-of (p-snd R))] | Acc]))
                      (parse-all Ts [T | Acc])))

\\ Inside a list: accumulate children until the matching close bracket (left in
\\ place for the caller) or EOF.
(define parse-children
  [] Acc -> (mkp (reverse Acc) [])
  [T | Ts] Acc -> (if (close-bracket? T)
                      (mkp (reverse Acc) [T | Ts])
                      (if (open-bracket? T)
                          (let R (parse-children Ts [])
                            (parse-children (rest-after-close (p-snd R))
                                            [[node T (p-fst R) (close-of (p-snd R))] | Acc]))
                          (parse-children Ts [T | Acc]))))

\\ --- identity renderer: emit every node's text in source order ---
\\ Emits directly (no intermediate giant string) so it stays O(n).
(define render-cst
  Nodes -> (render-nodes Nodes))

(define render-nodes
  [] -> true
  [N | Ns] -> (do (render-node N) (render-nodes Ns)))

(define render-node
  [node Open Children Close] -> (do (emit (tok-text Open))
                                    (do (render-nodes Children)
                                        (emit (tok-text-or-empty Close))))
  Leaf -> (emit (tok-text Leaf)))

\\ convenience: source string -> CST
(define parse-string
  S -> (parse (lex S)))
