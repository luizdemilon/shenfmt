\\ src/lex.shen
\\
\\ A TOTAL, comment-preserving tokenizer for Shen surface syntax. "Total" means
\\ every input character ends up in exactly one token's text, in source order —
\\ which is what makes the byte-exact round-trip (parse -> render == input) hold
\\ regardless of how the parser later nests things.
\\
\\ Token grammar follows tree-sitter-shen/grammar/grammar.js:
\\   symbol/atom : [^\s()[]{}"|]+        (\\ NOT a terminator: it can sit inside a symbol)
\\   cons bar    : |                      (the one char the BNF excludes from symbols)
\\   string      : "[^"]*"                (no backslash escapes)
\\   line comment: \\ ... to end of line  (recognised only at a token boundary)
\\   block comment: \* ... *\
\\   brackets    : ( ) [ ] { }            (each a single-char token)
\\   whitespace  : maximal run of \s
\\
\\ A token is [Kind Text]; Kind is one of:
\\   ws lcomment bcomment atom str cbar lparen rparen lbrack rbrack lbrace rbrace

(define tok
  Kind Text -> [Kind Text])

\\ the two chars we never write as literals in Shen source (one is a comment
\\ introducer, the other a string delimiter)
(define dq  -> (n->string 34))
(define bsl -> (n->string 92))

(define bracket?
  C -> (mem? C ["(" ")" "[" "]" "{" "}"]))

(define bracket-tok
  "(" -> (tok lparen "(")
  ")" -> (tok rparen ")")
  "[" -> (tok lbrack "[")
  "]" -> (tok rbrack "]")
  "{" -> (tok lbrace "{")
  "}" -> (tok rbrace "}"))

\\ a char that ends an atom run (whitespace or a structural delimiter). Note: the
\\ backslash is NOT here — once inside a symbol it is an ordinary symbol char.
(define atom-term?
  C -> (or (whitespace? C)
           (mem? C ["(" ")" "[" "]" "{" "}" (dq) "|"])))

\\ Tokenize a whole string.
(define lex
  S -> (lex-loop (str-explode S) []))

\\ Tail-recursive driver: pull one token, accumulate, reverse at end. Each
\\ scanner returns [Token | RemainingChars].
(define lex-loop
  [] Acc -> (reverse Acc)
  Cs Acc -> (let R (next-token Cs)
              (lex-loop (tl R) [(hd R) | Acc])))

(define next-token
  [C | Cs] -> (cond ((whitespace? C) (scan-ws [C | Cs] ""))
                    ((bracket? C)    [(bracket-tok C) | Cs])
                    ((= C "|")       [(tok cbar "|") | Cs])
                    ((= C (dq))      (scan-string Cs (dq)))
                    ((= C (bsl))     (scan-backslash Cs))
                    (true            (scan-atom [C | Cs] ""))))

\\ maximal whitespace run
(define scan-ws
  [] Acc -> [(tok ws Acc)]
  [C | Cs] Acc -> (if (whitespace? C)
                      (scan-ws Cs (@s Acc C))
                      [(tok ws Acc) | [C | Cs]]))

\\ symbol/number/boolean — a run up to (not including) the next atom terminator
(define scan-atom
  [] Acc -> [(tok atom Acc)]
  [C | Cs] Acc -> (if (atom-term? C)
                      [(tok atom Acc) | [C | Cs]]
                      (scan-atom Cs (@s Acc C))))

\\ string: opening quote already consumed by the caller, Acc holds it; read up to
\\ and including the closing quote (no escapes). Unterminated -> take to EOF.
(define scan-string
  [] Acc -> [(tok str Acc)]
  [C | Cs] Acc -> (if (= C (dq))
                      [(tok str (@s Acc (dq))) | Cs]
                      (scan-string Cs (@s Acc C))))

\\ A backslash at a token boundary: \\ -> line comment, \* -> block comment,
\\ anything else -> a lone backslash that begins an ordinary atom.
(define scan-backslash
  [] -> [(tok atom (bsl))]
  [C | Cs] -> (cond ((= C (bsl)) (scan-line-comment Cs (@s (bsl) (bsl))))
                    ((= C "*")   (scan-block-comment Cs (@s (bsl) "*")))
                    (true        (scan-atom [C | Cs] (bsl)))))

\\ line comment: to end of line; the newline is left for scan-ws.
(define scan-line-comment
  [] Acc -> [(tok lcomment Acc)]
  [C | Cs] Acc -> (if (= C (n->string 10))
                      [(tok lcomment Acc) | [C | Cs]]
                      (scan-line-comment Cs (@s Acc C))))

\\ block comment: up to and including the closing *\. Unterminated -> take to EOF.
(define scan-block-comment
  [] Acc -> [(tok bcomment Acc)]
  [C | Cs] Acc -> (if (block-end? C Cs)
                      [(tok bcomment (@s Acc (@s "*" (bsl)))) | (tl Cs)]
                      (scan-block-comment Cs (@s Acc C))))

(define block-end?
  C [D | _] -> (and (= C "*") (= D (bsl)))
  _ _ -> false)
