"host/host.lsp
 ============
 The Common Lisp half of shenfmt's host FFI, baked into the Shen image at build
 time (see nix/shen-shenfmt.nix). The S41 Shen kernel exposes no `(lisp. ...)`
 interop, so shenfmt's host primitives are compiled into the image directly and
 registered with the kernel via update-lambda-table, which makes them callable
 from Shen by name (see host/host.shen).

 shenfmt is a formatter, so its host I/O is BYTE-EXACT: slurp/read-stdin read raw
 characters (no line-ending translation) and emit/spit write strings verbatim
 (no added newline). The round-trip / idempotence tests depend on this.

 This file is also where shenfmt's run model lives: shenfmt.toplevel is the saved
 image's entry point, replacing the kernel REPL so running a Shen file produces
 no banner, prompts, or per-form echo.

 GOTCHA: this file is loaded with the reader in :PRESERVE case (set by the
 kernel's install.lsp). Common Lisp operators are therefore written UPPERCASE;
 kernel/Shen symbols keep their real (lower) case."

(IN-PACKAGE :CL-USER)

;; --- host primitives (Shen-callable once registered below) ---

;; Read the whole file at PATH as a string, verbatim (UTF-8, no line-ending
;; translation). FILE-LENGTH may over-count for multibyte input, so SUBSEQ to the
;; count READ-SEQUENCE actually filled.
(DEFUN shenfmt.slurp (Path)
  (WITH-OPEN-FILE (In Path :DIRECTION :INPUT :EXTERNAL-FORMAT :UTF-8)
    (LET* ((Buf (MAKE-STRING (FILE-LENGTH In)))
           (N (READ-SEQUENCE Buf In)))
      (SUBSEQ Buf 0 N))))

;; Read all of standard input as a string, character-exact.
(DEFUN shenfmt.read-stdin ()
  (WITH-OUTPUT-TO-STRING (Out)
    (DO ((C (READ-CHAR *STANDARD-INPUT* NIL :EOF)
            (READ-CHAR *STANDARD-INPUT* NIL :EOF)))
        ((EQ C :EOF))
      (WRITE-CHAR C Out))))

;; Write string S to PATH, replacing any existing contents (UTF-8). For -w.
(DEFUN shenfmt.spit (Path S)
  (WITH-OPEN-FILE (Out Path :DIRECTION :OUTPUT :IF-EXISTS :SUPERSEDE
                            :IF-DOES-NOT-EXIST :CREATE :EXTERNAL-FORMAT :UTF-8)
    (WRITE-STRING S Out))
  NIL)

;; Write string S to stdout verbatim (no trailing newline).
(DEFUN shenfmt.emit (S) (WRITE-STRING S *STANDARD-OUTPUT*) NIL)

;; Write string S to stderr verbatim.
(DEFUN shenfmt.emit-err (S) (WRITE-STRING S *ERROR-OUTPUT*) NIL)

;; Terminate the process with integer status CODE.
(DEFUN shenfmt.exit (Code) (SB-EXT:EXIT :CODE Code))

;; Process arguments after the binary name: (scriptfile arg1 arg2 ...).
(DEFUN shenfmt.argv () (CDR SB-EXT:*POSIX-ARGV*))

;; Explode string S into a list of 1-character strings, O(n). The pure-Shen
;; tlstr-based explode is O(n^2) in allocation (each tlstr copies the tail),
;; which exhausts the heap on multi-KB sources; this does it in one pass.
(DEFUN shenfmt.explode (S)
  (MAP (QUOTE LIST) (LAMBDA (CH) (STRING CH)) S))

;; String length in characters, O(1). The renderer tracks the output column by
;; summing text lengths, so this is called per token; the pure-Shen length (via
;; explode) would allocate a list each time.
(DEFUN shenfmt.strlen (S) (LENGTH S))

;; Concatenate a list of strings into one, O(total). The renderer collects output
;; pieces into a list and joins once here (pure-Shen @s folding is O(n^2)); this
;; lets -w / --check obtain the formatted text as a string.
(DEFUN shenfmt.concat (L) (FORMAT NIL "~{~A~}" L))

(update-lambda-table (QUOTE shenfmt.slurp) 1)
(update-lambda-table (QUOTE shenfmt.read-stdin) 0)
(update-lambda-table (QUOTE shenfmt.spit) 2)
(update-lambda-table (QUOTE shenfmt.emit) 1)
(update-lambda-table (QUOTE shenfmt.emit-err) 1)
(update-lambda-table (QUOTE shenfmt.exit) 1)
(update-lambda-table (QUOTE shenfmt.argv) 0)
(update-lambda-table (QUOTE shenfmt.explode) 1)
(update-lambda-table (QUOTE shenfmt.strlen) 1)
(update-lambda-table (QUOTE shenfmt.concat) 1)

;; --- run model ---

;; Load a Shen source file by evaluating each form for effect, with no result
;; echo or timing line (unlike the kernel's `load`). The type checker is off,
;; matching shenfmt's untyped runtime.
(DEFUN shenfmt.load-quiet (Path)
  (MAPC (LAMBDA (Form) (eval-kl (shen.shen->kl Form))) (read-file Path))
  NIL)

;; Saved-image toplevel (replaces the kernel REPL shen.shen):
;;   shen <file> [args...]   quiet load; the file's own forms drive everything
;;                           (entry.shen calls shenfmt-main on shenfmt.argv)
;;   shen --check <file>     type-checking load for `make check` (honours (tc +))
(DEFUN shenfmt.toplevel ()
  (SETQ *stinput* *STANDARD-INPUT*
        *stoutput* *STANDARD-OUTPUT*)
  (HANDLER-CASE
      (PROGN
        (shen.initialise_environment)
        (LET ((Args (CDR SB-EXT:*POSIX-ARGV*)))
          (COND ((NULL Args) NIL)
                ((STRING= (CAR Args) "--check")
                 (shen.check-eval-and-print (read-file (CADR Args))))
                (T (shenfmt.load-quiet (CAR Args)))))
        (FINISH-OUTPUT *STANDARD-OUTPUT*)
        (SB-EXT:EXIT :CODE 0))
    ;; A closed stdout (e.g. piping to `head`) is not an error for a filter.
    (STREAM-ERROR () (SB-EXT:EXIT :CODE 0))
    (ERROR (E)
      (FORMAT *ERROR-OUTPUT* "shenfmt: ~A~%" E)
      (FINISH-OUTPUT *ERROR-OUTPUT*)
      (SB-EXT:EXIT :CODE 1))))
