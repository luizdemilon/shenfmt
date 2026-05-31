\\ src/format.shen
\\
\\ CST -> Doc for the default style: "respect author line breaks". We keep the
\\ newlines the author chose and only normalize:
\\   - indentation: per-head body indent for ( ) forms (default 2, overridable
\\     via config); [ ] lists align continuation under the first element;
\\   - inter-token spacing: collapsed to a single space;
\\   - blank lines: runs collapsed to the configured max (default 1);
\\   - trailing whitespace removed; exactly one trailing newline at EOF.
\\ Comments are preserved in place. Output line-breaks come from the input, so
\\ formatting is a deterministic re-indent and is idempotent.

(define ws-node?
  [ws _] -> true
  _ -> false)

(define newlines-in
  [ws Text] -> (- (length (lines Text)) 1)
  _ -> 0)

(define imin
  A B -> (if (< A B) A B))

\\ Drop ws nodes, tagging each remaining content node with its preceding gap.
(define collect-items
  Raw -> (collect-h Raw 0 false []))

(define collect-h
  [] _ _ Acc -> (reverse Acc)
  [N | Ns] Pend Seen Acc -> (if (ws-node? N)
                                (collect-h Ns (+ Pend (newlines-in N)) Seen Acc)
                                (collect-h Ns 0 true [[(gap-kind Pend Seen) N] | Acc])))

\\ A gap is "first" (hugs the bracket, no separator), "space" (same line), or
\\ [nl N] (N newlines, capped at max-blank+1).
(define gap-kind
  _ false -> first
  0 true -> space
  Pend true -> [nl (imin Pend (+ (cfg-int max-blank) 1))])

(define gap->sep
  first -> (dnil)
  space -> (dtext " ")
  [nl N] -> (dnl N))

\\ A node sequence (with ws) -> Doc.
(define seq->doc
  Nodes -> (items->doc (collect-items Nodes)))

(define items->doc
  [] -> (dnil)
  [[G N] | Rest] -> (dcat (gap->sep G) (dcat (node->doc N) (items->doc Rest))))

\\ A content node -> Doc. Leaves render verbatim; bracketed forms recurse with the
\\ right indentation anchor (per-head body indent for ( ); first-element align
\\ for [ ]).
(define node->doc
  [node Open Children Close] -> (form->doc (tok-text Open)
                                           (collect-items Children)
                                           (tok-text-or-empty Close))
  L -> (dtext (tok-text L)))

(define form->doc
  "[" Items Close -> (wrap "[" (dalign (items->doc Items)) Close)
  "(" Items Close -> (wrap "(" (daligno (- (form-indent Items) 1) (items->doc Items)) Close))

(define wrap
  Open Body Close -> (dcat (dtext Open) (dcat Body (dtext Close))))

\\ body indent of a ( ) form = the per-head rule for its head symbol
(define form-indent
  Items -> (head-indent (head-text Items)))

(define head-text
  [] -> ""
  [[_ N] | _] -> (node-head-text N))

(define node-head-text
  [node _ _ _] -> ""
  [_ Text] -> Text)

\\ Top-level forms render at column 0.
(define fmt-nodes
  Nodes -> (seq->doc Nodes))

\\ Format a whole source string -> formatted string (exactly one trailing newline).
(define fmt-string
  S -> (let Nodes (parse-string S)
         (if (empty? Nodes)
             ""
             (@s (render-doc (cfg-int width) (fmt-nodes Nodes)) (lf)))))
