{ lib, stdenvNoCC, fetchzip, sbcl }:

# shenfmt's Shen runtime: the latest Shen kernel (S41) built natively on SBCL,
# with shenfmt's Common Lisp host layer (host/host.lsp) baked into the saved
# image. The result is a native `shen` binary whose toplevel runs a Shen file
# quietly (no REPL) -- see host/host.lsp for the host primitives + run model.
#
# This is the same kernel source nixpkgs' `shen-sbcl` uses; we diverge only in
# (a) loading host/host.lsp before the image is saved, and (b) saving with
# shenfmt.toplevel instead of the kernel REPL.

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "shen-shenfmt";
  version = "41";

  src = fetchzip {
    url = "https://www.shenlanguage.org/Download/S${finalAttrs.version}.zip";
    hash = "sha256-uWGMET1zjGbI/+yM1zeMfhVYBgrGawafAEBBGXANXGE=";
  };

  nativeBuildInputs = [ sbcl ];
  dontStrip = true; # stripping corrupts the saved SBCL image

  # shenfmt's CL host layer, copied in and baked into the image (see postPatch).
  hostLayer = ../host/host.lsp;

  postPatch = ''
    # Let SBCL set the *release* global (kernel hardcodes "2.0.0"); as nixpkgs.
    substituteInPlace Primitives/globals.lsp \
      --replace-fail '"2.0.0"' '(LISP-IMPLEMENTATION-VERSION)'

    # Skip the Shen Standard Library (and its interactive prompt): shenfmt is
    # self-contained over the kernel (it defines its own helpers in util.shen),
    # and the S41 stdlib's helpers (e.g. trim) would collide.
    substituteInPlace install.lsp \
      --replace-fail '(Y-OR-N-P "Load Shen Standard Library? ")' 'NIL'

    # Neutralise the kernel's own SBCL save (a leading no-op form, then skip the
    # original save via the always-false #+(OR) reader conditional) so control
    # returns to us. The token is quote-free, so substitution stays simple.
    substituteInPlace install.lsp \
      --replace-fail '(SAVE-LISP-AND-DIE "sbcl-shen.exe"' \
                     '(VALUES) #+(OR) (SAVE-LISP-AND-DIE "sbcl-shen.exe"'

    # Bake in shenfmt's host layer and save the real image with shenfmt.toplevel.
    cp ${finalAttrs.hostLayer} shenfmt-host.lsp
    cat >> install.lsp <<'LISP'
    #+SBCL (PROGN
             (LOAD "shenfmt-host.lsp")
             (SAVE-LISP-AND-DIE "shen" :SAVE-RUNTIME-OPTIONS T :EXECUTABLE T
                                       :TOPLEVEL (FUNCTION shenfmt.toplevel)))
    LISP
  '';

  buildPhase = ''
    runHook preBuild
    sbcl --noinform --no-sysinit --no-userinit --disable-debugger --load install.lsp
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 shen "$out/bin/shen"
    runHook postInstall
  '';

  meta = {
    description = "Shen S41 kernel on SBCL with shenfmt's host layer baked in";
    homepage = "https://shenlanguage.org";
    license = lib.licenses.bsd3;
    platforms = sbcl.meta.platforms;
    mainProgram = "shen";
  };
})
