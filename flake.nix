{
  description = "shenfmt — a configurable formatter and style-detector for Shen (S41 on SBCL)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  # The pinned shen-sources corpus the gates run against (same pin tree-sitter-shen uses).
  inputs.shen-sources = {
    url = "github:Shen-Language/shen-sources";
    flake = false;
  };

  outputs = { self, nixpkgs, shen-sources }:
    let
      # Built natively from the S41 Shen kernel + nixpkgs sbcl, so every system
      # nixpkgs ships sbcl for works.
      systems = [ "aarch64-darwin" "x86_64-darwin" "x86_64-linux" "aarch64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
      pkgsFor = system: nixpkgs.legacyPackages.${system};

      # Source modules in load order — single source of truth in runtime.txt,
      # shared with the Makefile so the two lists can't drift.
      runtime = nixpkgs.lib.filter (s: s != "")
        (nixpkgs.lib.splitString "\n" (nixpkgs.lib.fileContents ./runtime.txt));
      runtimePaths = builtins.concatStringsSep " " (map (f: "${self}/${f}") runtime);
    in
    {
      packages = forAllSystems (system:
        let
          pkgs = pkgsFor system;
          # The Shen runtime shenfmt runs on: S41 kernel + shenfmt's host layer.
          shen-shenfmt = pkgs.callPackage ./nix/shen-shenfmt.nix { };
          # The concatenated program (modules in runtime.txt order).
          program = pkgs.runCommand "shenfmt.shen" { } ''
            cat ${runtimePaths} > $out
          '';
          # The installable CLI: the shen image wrapped to load the program, so
          # `shenfmt` is self-contained (no repo or devShell needed).
          shenfmt = pkgs.runCommand "shenfmt"
            {
              nativeBuildInputs = [ pkgs.makeWrapper ];
              meta.mainProgram = "shenfmt";
            } ''
            makeWrapper ${shen-shenfmt}/bin/shen $out/bin/shenfmt --add-flags ${program}
          '';
        in
        {
          inherit shen-shenfmt shenfmt;
          default = shenfmt;
        });

      devShells = forAllSystems (system:
        let
          pkgs = pkgsFor system;
          shen-shenfmt = self.packages.${system}.shen-shenfmt;
        in
        {
          default = pkgs.mkShellNoCC {
            packages = [
              shen-shenfmt
              pkgs.gnumake
              pkgs.coreutils
              pkgs.findutils
              pkgs.gnugrep
              pkgs.diffutils
            ];
            shellHook = ''
              echo "shenfmt devShell · shen S41 (make build && ./bin/shenfmt -)  ·  make test [CORPUS=dir]"
            '';
          };
        });

      # `nix flake check` runs the two style-independent gates over the pinned
      # shen-sources corpus: losslessness (parse->render == input) and idempotence
      # (format twice == format once).
      checks = forAllSystems (system:
        let
          pkgs = pkgsFor system;
          shen = self.packages.${system}.shen-shenfmt;
          prog = pkgs.runCommand "shenfmt-program" { } ''
            cat ${runtimePaths} > $out
          '';
          tools = [ shen pkgs.coreutils pkgs.findutils pkgs.diffutils ];
        in
        {
          roundtrip = pkgs.runCommand "shenfmt-roundtrip" { nativeBuildInputs = tools; } ''
            fail=0; n=0
            while IFS= read -r -d "" f; do
              n=$((n + 1))
              if ! shen ${prog} __identity "$f" | diff -q - "$f" >/dev/null 2>&1; then
                echo "FAIL roundtrip: $f"; fail=$((fail + 1))
              fi
            done < <(find ${shen-sources} -name "*.shen" -print0)
            echo "roundtrip: $((n - fail))/$n byte-exact"
            [ "$fail" -eq 0 ] || exit 1
            touch $out
          '';

          idempotence = pkgs.runCommand "shenfmt-idempotence" { nativeBuildInputs = tools; } ''
            fail=0; n=0; a=$(mktemp); b=$(mktemp)
            while IFS= read -r -d "" f; do
              n=$((n + 1))
              shen ${prog} "$f" > "$a" 2>/dev/null
              shen ${prog} "$a" > "$b" 2>/dev/null
              if ! diff -q "$a" "$b" >/dev/null 2>&1; then
                echo "NON-IDEMPOTENT: $f"; fail=$((fail + 1))
              fi
            done < <(find ${shen-sources} -name "*.shen" -print0)
            echo "idempotent: $((n - fail))/$n"
            [ "$fail" -eq 0 ] || exit 1
            touch $out
          '';
        });

      formatter = forAllSystems (system: (pkgsFor system).nixpkgs-fmt);
    };
}
