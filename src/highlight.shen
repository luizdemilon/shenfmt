\\ src/highlight.shen
\\
\\ ANSI syntax highlighting, reusing the lexer's token classification. Applied as
\\ a post-pass over already-formatted (or raw) text: re-lex, then wrap each token
\\ in ANSI escapes. Because it only wraps token text and re-emits the original
\\ whitespace verbatim, it never disturbs the layout the formatter produced.

\\ map a token to a highlight class
(define classify
  [ws _] -> hl-ws
  [lcomment _] -> hl-comment
  [bcomment _] -> hl-comment
  [str _] -> hl-string
  [cbar _] -> hl-bar
  [atom T] -> (atom-class T)
  [_ _] -> hl-bracket)

(define atom-class
  T -> (cond ((arrow? T) hl-arrow)
             ((number-atom? T) hl-number)
             ((keyword? T) hl-keyword)
             ((var-atom? T) hl-var)
             (true hl-symbol)))

(define arrow?
  T -> (mem? T ["->" "<-" "-->" "<--"]))

(define keyword?
  T -> (mem? T ["define" "defmacro" "datatype" "defprolog" "defcc" "package"
                "let" "where" "if" "cond" "do" "/." "lambda"]))

(define digit-char?
  C -> (let N (string->n C) (and (>= N 48) (<= N 57))))

(define number-atom?
  T -> (let C (pos T 0)
         (or (digit-char? C)
             (and (mem? C ["-" "+" "."])
                  (and (> (str-length T) 1) (digit-char? (pos T 1)))))))

\\ a Shen variable is a symbol whose first character is uppercase
(define var-atom?
  T -> (let N (string->n (pos T 0)) (and (>= N 65) (<= N 90))))

\\ --- ANSI (terminal) ---
(define ansi-code
  hl-comment -> "90"
  hl-string -> "32"
  hl-number -> "36"
  hl-keyword -> "35;1"
  hl-arrow -> "33"
  hl-bar -> "33"
  hl-var -> "34"
  hl-bracket -> "90"
  hl-symbol -> ""
  hl-ws -> "")

(define esc
  Code -> (@s (n->string 27) (@s "[" (@s Code "m"))))

(define paint-ansi
  "" T -> T
  Code T -> (@s (esc Code) (@s T (esc "0"))))

(define ansi-tok
  Tok -> (paint-ansi (ansi-code (classify Tok)) (tok-text Tok)))

(define hl-ansi
  S -> (shenfmt.concat (map (function ansi-tok) (lex S))))

\\ --- dispatch ---
(define paint-with
  none S -> S
  ansi S -> (hl-ansi S))
