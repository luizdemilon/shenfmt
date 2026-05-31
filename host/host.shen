\\ host/host.shen
\\
\\ The Shen half of shenfmt's host FFI: thin wrappers over the Common Lisp host
\\ primitives baked into the Shen image (see host/host.lsp). This is the only
\\ platform-specific Shen module; all of shenfmt's I/O (file slurp, stdin, file
\\ write, stdout/stderr, argv, exit) is funnelled through here.
\\
\\ The primitives (shenfmt.slurp / shenfmt.read-stdin / shenfmt.spit / ...) are
\\ registered with the kernel via update-lambda-table at image-build time, so
\\ they are callable from Shen by name. (S41 has no `(lisp. ...)` interop, so the
\\ CL lives in the image, not inline here.)
\\
\\ Names here deliberately avoid the kernel's own `read-file` (which reads
\\ s-expressions, lossily) and `print` — shenfmt needs raw, byte-exact text.

\\ Read the whole file at PATH as a string, verbatim.
(define slurp
  Path -> (shenfmt.slurp Path))

\\ Read all of standard input as a string, verbatim.
(define read-stdin
  -> (shenfmt.read-stdin))

\\ Write string S to PATH, replacing existing contents (used by `-w`).
(define spit
  Path S -> (shenfmt.spit Path S))

\\ Write string S to stdout verbatim (no added newline).
(define emit
  S -> (shenfmt.emit S))

\\ Write string S to stderr verbatim.
(define emit-err
  S -> (shenfmt.emit-err S))

\\ Terminate the process with integer status CODE.
(define cli-exit
  Code -> (shenfmt.exit Code))

\\ The user's command-line arguments. The saved-image toplevel passes
\\ [scriptfile | args], so the user's args are the tail.
(define cli-args
  -> (tl (shenfmt.argv)))
