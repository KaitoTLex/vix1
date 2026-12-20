{
  description = "A Neovim configuration for the stubborn Nixian hacker";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    nixCats.url = "github:BirdeeHub/nixCats-nvim";
    # pinned by rev so `nix flake update` can't move opencode (2.4.3, see
    # opencodePackage) and opencode.nvim away from each other: bump them together
    # by editing both revs.
    # opencode.nvim comes from main because its only release (1.0.2, the one in
    # nixpkgs) speaks the v1 API; switch to a tag once 2.0.0 is released
    nixpkgs-opencode.url = "github:nixos/nixpkgs/478c8314389ef60a6286b825d8ab363ab62f73bd";
    plugins-opencode-nvim = {
      url = "github:nickjvandyke/opencode.nvim/4851ae503585dc5142ad66a98e8952a74e1f7b3a";
      flake = false;
    };

    plugins-blink-ripgrep = {
      url = "github:mikavilpas/blink-ripgrep.nvim";
      flake = false;
    };

    plugins-pomo-nvim = {
      url = "github:epwalsh/pomo.nvim";
      flake = false;
    };

    plugins-remote-ssh = {
      url = "github:inhesrom/remote-ssh.nvim";
      flake = false;
    };

    # the koyori binary and its koyori.nvim runtime come from this one input, so
    # they always match. No nixpkgs follows: koyori asserts its pinned rustc
    koyori.url = "github:kaitotlex/koyori";
  };
  outputs =
    {
      self,
      nixpkgs,
      nixCats,
      ...
    }@inputs:
    let
      inherit (nixCats) utils;
      luaPath = "${./.}";
      forEachSystem = utils.eachSystem nixpkgs.lib.platforms.all;
      extra_pkg_config = {
        allowUnfree = true;
      };
      # pinned to 1.12: SymbolServer.jl (used by LanguageServer.jl) breaks on 1.13
      # (KeyError :_apply). -bin: source builds fail on darwin (1.13: OpenBLAS tests,
      # 1.12: withPackages writes to $HOME in the sandbox)
      # installCheck runs julia's full test suite, which segfaults in stress.jl on some
      # kernels; withPackages captures the unwrapped julia, so re-point it at ours
      juliaWithLS =
        pkgs:
        let
          julia = pkgs.julia_112-bin.overrideAttrs { doInstallCheck = false; };
        in
        (pkgs.julia_112-bin.withPackages.override { inherit julia; }) [
          "LanguageServer"
          "StaticLint"
          "SymbolServer"
        ];
      opencodePkgs = pkgs: inputs.nixpkgs-opencode.legacyPackages.${pkgs.stdenv.hostPlatform.system};
      # koyori is packaged for x86_64-linux and aarch64-linux only; elsewhere the
      # koyori category is off, so its definitions below are never evaluated
      koyoriPkgs = pkgs: inputs.koyori.packages.${pkgs.stdenv.hostPlatform.system} or null;
      # nixpkgs-opencode packages 2.4.1 (cached). These are the only values
      # NixOS/nixpkgs#596779 (2.4.1 -> 2.4.3, unmerged) changes; drop the override
      # once nixpkgs-opencode moves to a rev that has 2.4.3
      opencodePackage =
        pkgs:
        (opencodePkgs pkgs).opencode.overrideAttrs (prev: {
          version = "2.4.3";
          src = prev.src.override { hash = "sha256-pNxwS2rlG+P3513tUl2XojZBLzbMfaO3gr/EkgYZgfA="; };
          node_modules = prev.node_modules.overrideAttrs {
            outputHash =
              if pkgs.stdenv.hostPlatform.isDarwin then
                "sha256-P9m3xEXxzIYsKtfc8udM9fIdsOFPa824SNxgBfmHHY4="
              else
                "sha256-9xt5sfN+IaNltITuhitVM2ffRZZgFcwDLlxTu1H7bWY=";
          };
        });
      # merged over ~/.config/opencode by OPENCODE_CONFIG, so global settings still apply.
      # The abliterated DeepSeek model runs on mi2; Tailscale Serve exposes its
      # loopback API to the tailnet over HTTPS, never a LAN address.
      opencodeConfig =
        pkgs:
        pkgs.writeText "opencode.json" (
          builtins.toJSON {
            "$schema" = "https://opencode.ai/config.json";
            # Don't inherit a local model (e.g. llama.cpp on 127.0.0.1:8080) from
            # ~/.config/opencode: default to the remote abliterated model here.
            model = "mi2/v41-flash-1214";
            # todowrite is off by default: the agent's checklist shows in the TUI sidebar
            experimental.todo = true;
            provider.mi2 = {
              npm = "@ai-sdk/openai-compatible";
              name = "mi2";
              options = {
                baseURL = "https://mi2.tail7070c8.ts.net/v1";
                timeout = 1800000;
                chunkTimeout = 600000;
                headers."miniidaho-session" = "opencode-kronii";
              };
              models."v41-flash-1214" = {
                name = "DeepSeek V4.1 Flash 1214 abliterated (mi2)";
                tool_call = true;
                reasoning = true;
                temperature = true;
                attachment = true;
                options = {
                  temperature = 0.6;
                  top_p = 0.95;
                };
                modalities = {
                  input = [
                    "text"
                    "image"
                  ];
                  output = [ "text" ];
                };
                limit = {
                  context = 1048576;
                  output = 32768;
                };
              };
            };
          }
        );
      dependencyOverlays = (import ./nix/overlays.nix) ++ [
        (utils.standardPluginOverlay inputs)
      ];
      # see :help nixCats.flake.outputs.categories
      # and
      # :help nixCats.flake.outputs.categoryDefinitions.scheme
      categoryDefinitions =
        {
          pkgs,
          settings,
          categories,
          name,
          ...
        }@packageDef:
        {
          # lspsAndRuntimeDeps: this section is for dependencies that should be
          # available at RUN TIME for plugins. Will be available to PATH within
          # neovim terminal this includes LSPs
          lspsAndRuntimeDeps = {
            general = with pkgs; [
              # essential
              ripgrep
              git
              curl
              python313Packages.pylatexenc
              python313Packages.pynvim
              python313
              tree-sitter
              fd
              (opencodePackage pkgs)
              openssh
              rsync
              coreutils

              # lsps (minimal because should be provided per-project by nix)
              nixd
              tinymist
              elmPackages.elm
              elmPackages.elm-language-server
              arduino-language-server
              harper
              lua-language-server
              lean4
              metals
              coursier
              clang
              jdt-language-server
              (juliaWithLS pkgs)
              vhdl-ls
              svls
              svelte-language-server
              tailwindcss-language-server
              texlab
              verible
              iverilog
              nushell
              python313Packages.python-lsp-server

              zulu
              # latex

              # formatters
              nixfmt
              prettier
              taplo
              typstyle
              rustfmt
              black
              stylua
              marksman
              google-java-format

              libnotify
            ];
            koyori = [ (koyoriPkgs pkgs).koyori ];
          };

          environmentVariables = {
            general = {
              OPENCODE_CONFIG = "${opencodeConfig pkgs}";
            };
          };

          # install lz.n and treesitter grammars
          startupPlugins = {
            #gitPlugins = with pkgs.neovimPlugins; [ ];
            general = with pkgs.vimPlugins; [
              lz-n
              (nvim-treesitter.withPlugins (
                p:
                (with p; [
                  lua
                  c
                  javascript
                  typescript
                  rust
                  haskell
                  typst
                  latex
                  nix
                  json
                  java
                  toml
                  yaml
                  markdown
                  markdown_inline
                  svelte
                  css
                  html
                  vim
                  bash
                  make
                  gitcommit
                  meson
                  nu
                  tsx
                  scala
                  python
                  julia
                  systemverilog
                ])
              ))
              # for some reason trigger_load still fails to load this in the
              # proper order
              telescope-ui-select-nvim
              telescope-fzf-native-nvim
              nvim-metals
            ];
          };

          # plugins which are installed, but not loaded, and will be handled by
          # lz.n (not necessarily lazy loaded)
          optionalPlugins = {
            koyori = [ (koyoriPkgs pkgs).koyori-nvim ];
            gitPlugins = with pkgs.neovimPlugins; [
              blink-ripgrep
              opencode-nvim
              pomo-nvim
              remote-ssh
            ];
            general = with pkgs.vimPlugins; [
              # orgmode
              verilog_systemverilog-vim
              nvim-autopairs
              nvim-lspconfig
              which-key-nvim
              telescope-nvim
              markdown-preview-nvim
              render-markdown-nvim
              nvim-web-devicons
              oil-nvim
              harpoon2
              toggleterm-nvim
              trouble-nvim
              lualine-nvim
              bufferline-nvim
              nvim-tree-lua
              mini-ai
              mini-hipatterns
              mini-surround
              mini-starter
              cellular-automaton-nvim
              indent-blankline-nvim
              fidget-nvim
              mini-bufremove
              neogit
              gitsigns-nvim
              barbecue-nvim
              undotree
              conform-nvim
              neocord
              rustaceanvim
              crates-nvim
              haskell-tools-nvim
              lsp_lines-nvim
              vim-sleuth
              typescript-tools-nvim
              blink-cmp
              tailwind-tools-nvim
              typst-preview-nvim
              lsp-progress-nvim
              lazydev-nvim
              plenary-nvim
              obsidian-nvim
              blink-compat
              nvim-metals
              vim-scala
              vim-wakatime
              # colorschemes
              rose-pine
              oxocarbon-nvim
              kanagawa-nvim
            ];
          };

          # shared libraries to be added to LD_LIBRARY_PATH
          # variable available to nvim runtime
          sharedLibraries = {
            general = with pkgs; [
              # libgit2
            ];
          };
        };
      packageDefinitions = {
        nvim =
          { pkgs, ... }:
          {
            settings = {
              wrapRc = true;
              aliases = [
                "vim"
                "vi"
              ];
            };
            categories = {
              general = true;
              gitPlugins = true;
              customPlugins = true;
              koyori = koyoriPkgs pkgs != null;
              bin = {
                websocat = "${pkgs.websocat}/bin/websocat";
                tinymist = "${pkgs.tinymist}/bin/tinymist";
                # julials must use the julia that has LanguageServer, not whatever is first on PATH
                julia = "${juliaWithLS pkgs}/bin/julia";
              };
              nixdExtras = {
                nixpkgs = inputs.nixpkgs.outPath;
                flake-path = inputs.self.outPath;
                system = pkgs.stdenv.hostPlatform.system;
              };
            };
          };
        nvim-no-rc =
          { pkgs, ... }:
          {
            settings = {
              wrapRc = false;
              aliases = [ ];
            };
            categories = {
              general = true;
              gitPlugins = true;
              koyori = koyoriPkgs pkgs != null;
              nixdExtras = {
                nixpkgs = inputs.nixpkgs.outPath;
                flake-path = inputs.self.outPath;
                system = pkgs.stdenv.hostPlatform.system;
              };
            };
          };
      };
      defaultPackageName = "nvim";
    in
    forEachSystem (
      system:
      let
        nixCatsBuilder = utils.baseBuilder luaPath {
          inherit
            nixpkgs
            system
            dependencyOverlays
            extra_pkg_config
            ;
        } categoryDefinitions packageDefinitions;
        defaultPackage = nixCatsBuilder defaultPackageName;
        pkgs = import nixpkgs { inherit system; };
        fullscreenLauncher = pkgs.writeShellApplication {
          name = "nvim-fullscreen";
          text = ''
            exec ${pkgs.kitty}/bin/kitty --start-as fullscreen --class viminal2 \
              ${defaultPackage}/bin/nvim "$@"
          '';
        };
      in
      {
        packages = utils.mkAllWithDefault defaultPackage // {
          fullscreen = fullscreenLauncher;
        };

        apps.fullscreen = {
          type = "app";
          program = "${fullscreenLauncher}/bin/nvim-fullscreen";
          meta.description = "Open Neovim in a fullscreen Kitty window";
        };

        checks =
          nixpkgs.lib.optionalAttrs
            (builtins.elem system [
              "x86_64-linux"
              "aarch64-linux"
            ])
            {
              nvim = pkgs.runCommand "nvim-regressions" { nativeBuildInputs = [ pkgs.python3 ]; } ''
                mkdir -p /tmp/opencode
                python3 ${./tests/terminal.py} ${defaultPackage}/bin/nvim
                touch "$out"
              '';
            };

        devShells = {
          default = pkgs.mkShell {
            name = defaultPackageName;
            packages = [
              defaultPackage
            ]
            ++ (with pkgs; [
              lua-language-server
              nixfmt
              stylua
            ]);
          };
        };

        formatter = pkgs.treefmt;
      }
    )
    // {
      overlays = utils.makeOverlays luaPath {
        inherit nixpkgs dependencyOverlays extra_pkg_config;
      } categoryDefinitions packageDefinitions defaultPackageName;

      nixosModules.default = utils.mkNixosModules {
        inherit
          defaultPackageName
          dependencyOverlays
          luaPath
          categoryDefinitions
          packageDefinitions
          extra_pkg_config
          nixpkgs
          ;
      };
      homeModule = utils.mkHomeModules {
        inherit
          defaultPackageName
          dependencyOverlays
          luaPath
          categoryDefinitions
          packageDefinitions
          extra_pkg_config
          nixpkgs
          ;
      };
      inherit utils;
      inherit (utils) templates;
    };

}
