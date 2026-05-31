# shenfmt — build and test.
#
# shenfmt is written in Shen (S41 kernel on SBCL). The custom `shen` image (see
# nix/shen-shenfmt.nix) runs a Shen file quietly via its toplevel, so we
# concatenate the source modules (in dependency order) into one file and run it.
#
# The test targets need the `shen` image. If it isn't on PATH (i.e. you're not in
# the Nix devShell / direnv hasn't loaded), they transparently re-run themselves
# inside `nix develop`, so `make test` works from a bare shell too.

SHEN ?= shen
HAVE_SHEN := $(shell command -v $(SHEN) 2>/dev/null)

# Runtime load order (single source of truth, also read by flake.nix). entry.shen
# MUST be last (it invokes shenfmt-main).
RUNTIME := $(shell cat runtime.txt)

DIST = dist/shenfmt.shen

.PHONY: build check test roundtrip idempotence demo clean

# build / clean need no `shen` (build just concatenates; clean just removes).
build: $(DIST)

$(DIST): $(RUNTIME)
	@mkdir -p dist
	@cat $(RUNTIME) > $(DIST)
	@echo "built $(DIST)"

check:
	@echo "shenfmt: no typed contract surface yet"

clean:
	@rm -rf dist

ifeq ($(HAVE_SHEN),)
# No `shen` on PATH: re-run the shen-dependent goals inside the Nix devShell.
roundtrip idempotence test demo:
	@nix develop --command $(MAKE) $@ CORPUS="$(CORPUS)"
else
# Byte-exact round-trip (losslessness) and idempotence over shenfmt's own sources;
# pass CORPUS=<dir> to extend both to a larger tree (e.g. the shen-sources corpus).
roundtrip: build
	@./test/roundtrip.sh $(CORPUS)

idempotence: build
	@./test/idempotence.sh $(CORPUS)

test: roundtrip idempotence

# Colorized before/after + detected style, in the terminal.
demo: build
	@./demo/demo.sh
endif
