\\ demo/sample.shen — a deliberately messy sample, to show shenfmt at work.
\\ Bad indentation, hand-aligned arrows, doubled spaces, stray blank lines and a
\\ space-less cons are all normalized; comments are kept in place.

(define  map
  {(A --> B) --> (list A) --> (list B)}
   _ []      -> []
   F [X|Xs]  -> [(F X) | (map F Xs)])



(define factorial
  0 -> 1
   N ->   (* N (factorial (- N 1))))

(datatype bool
  if (element? X [true false])
  ________________________
  X : bool;)

(define greet
   Name -> (let Msg (@s "hello, " Name)
       (output "~A~%" Msg)))      \\ a trailing comment, kept where it is
