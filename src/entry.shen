\\ src/entry.shen
\\
\\ Program entry point. The saved-image toplevel (host/host.lsp) loads this
\\ concatenated program and passes the command line as [scriptfile | args];
\\ cli-args (host/host.shen) drops the scriptfile. Must be concatenated LAST
\\ (see Makefile).

(shenfmt-main (cli-args))
