{
  description = "Root homepage for averagechris.github.io";

  nixConfig = {
    extra-substituters = ["https://averagechris-dotfiles.cachix.org"];
    extra-trusted-public-keys = ["averagechris-dotfiles.cachix.org-1:VwJkl5dG1+xGDY5x884mH/kVwwpgwBAdBKIF3BZiia4="];
  };

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    flake-utils.url = "github:numtide/flake-utils";
    # Compatibility forwarding.
    fleet.url = "github:averagechris/fleet";
  };

  outputs = {
    self,
    nixpkgs,
    flake-utils,
    fleet,
  }:
    {
      # Temporary compatibility layer for consumers of the site's old lib output.
      lib = fleet.lib;
    }
    // flake-utils.lib.eachDefaultSystem (
      system: let
        pkgs = nixpkgs.legacyPackages.${system};
        python = pkgs.python3;
        mkApp = name: script: {
          type = "app";
          program = pkgs.lib.getExe (
            pkgs.writeShellApplication {
              inherit name;
              runtimeInputs = [python];
              text = script;
            }
          );
        };

        buildPagesScript = pkgs.writeShellApplication {
          name = "build-pages";
          runtimeInputs = [
            python
            pkgs.gitMinimal
            pkgs.curl
            pkgs.zola
          ];
          text = ''
            ${repoScripts}
            exec python3 -m averagechris_site.build "$@"
          '';
        };

        refreshPagesScript = pkgs.writeShellApplication {
          name = "refresh-pages";
          runtimeInputs = [
            python
            pkgs.gitMinimal
            pkgs.curl
            pkgs.zola
          ];
          text = ''
            ${repoScripts}
            exec python3 scripts/refresh_pages.py "$@"
          '';
        };

        nixFormatter = pkgs.writeShellApplication {
          name = "alejandra";
          runtimeInputs = [pkgs.alejandra];
          text = ''
            if [[ $# -eq 0 ]]; then
              exec alejandra -q .
            fi

            exec alejandra -q "$@"
          '';
        };

        repoScripts = ''
          export PYTHONUNBUFFERED=1
          export GIT_TERMINAL_PROMPT=0
          repo_root="$(git rev-parse --show-toplevel 2>/dev/null || jj root)"
          cd "$repo_root"
          export PYTHONPATH="$repo_root/scripts''${PYTHONPATH:+:$PYTHONPATH}"
        '';

        # Cache website build tools separately in fleet-ci-closure.
        websiteAppNames = [
          "build-pages"
          "refresh-pages"
          "serve"
        ];
        uncachedPackageNames = [
          "flake-output-cache"
          "fleet-ci-closure"
        ];
        # Cache app closures by linking the derivation root of conventional
        # $out/bin/<program> app paths. If a future app uses a nonstandard
        # program layout, give it a package output instead of relying on this.
        appProgramRoot = program: builtins.dirOf (builtins.dirOf program);
        flakeOutputCache = let
          cachePaths = let
            packageOutputs = self.packages.${system} or {};
            appOutputs = self.apps.${system} or {};
            cacheablePackageNames = builtins.filter (name: !(builtins.elem name uncachedPackageNames)) (builtins.attrNames packageOutputs);
            cacheableAppNames = builtins.filter (name: !(builtins.elem name websiteAppNames)) (builtins.attrNames appOutputs);
          in
            (map (name: packageOutputs.${name}) cacheablePackageNames)
            ++ (map (name: appProgramRoot appOutputs.${name}.program) cacheableAppNames)
            ++ [
              self.devShells.${system}.default
              self.formatter.${system}
            ];
        in
          pkgs.runCommand "averagechris-site-flake-output-cache" {} ''
            mkdir -p "$out/nix-support"
            cat > "$out/nix-support/cache-paths" <<'EOF'
            ${builtins.concatStringsSep "\n" (map toString cachePaths)}
            EOF
          '';
      in {
        apps = {
          build-pages = {
            type = "app";
            program = pkgs.lib.getExe buildPagesScript;
          };

          refresh-pages = {
            type = "app";
            program = pkgs.lib.getExe refreshPagesScript;
          };

          add-project = mkApp "add-project" ''
            ${repoScripts}
            exec python3 scripts/add_project.py "$@"
          '';

          note = mkApp "note" ''
            ${repoScripts}
            exec python3 scripts/note.py "$@"
          '';

          serve = mkApp "serve" ''
            ${repoScripts}
            if [[ ! -d dist/site ]]; then
              printf 'missing dist/site; run: nix run .#build-pages\n' >&2
              exit 1
            fi
            exec python3 scripts/serve_pages_alike.py dist/site "''${1:-8000}"
          '';
        };

        devShells.default = pkgs.mkShell {
          packages = [
            python
            pkgs.alejandra
            pkgs.zola
          ];
        };

        # Runtime tools for the GitHub Pages candidate build.
        packages.fleet-ci-closure = pkgs.symlinkJoin {
          name = "fleet-ci-closure";
          paths = [
            buildPagesScript
            refreshPagesScript
          ];
        };

        packages.flake-output-cache = flakeOutputCache;

        formatter = nixFormatter;
      }
    );
}
