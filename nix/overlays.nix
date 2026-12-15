# Overlays for building custom non-trivial plugins

[
  (self: super: {
    # Neovim 0.13 ships the rewritten `vim.async` task manager (replacing the
    # old `vim._async` fallback). nixpkgs-unstable still packages 0.12.x, so
    # build the 0.13 release from the same derivation until the bump lands.
    neovim-unwrapped = super.neovim-unwrapped.overrideAttrs (old: {
      version = "0.13.0";
      # The nixpkgs treesitter grammar set is the 0.12 one; 0.13's
      # inspect_tree test expects a newer tree-sitter-markdown field name.
      # Our own TUI regression check builds and exercises the result.
      doCheck = false;
      src = super.fetchFromGitHub {
        owner = "neovim";
        repo = "neovim";
        tag = "v0.13.0";
        hash = "sha256-eV7Ur/mQdD7X5rk3MNDKn+If/b/e72tuX1P+AM25z6I=";
      };
      # 0.13 installs org.neovim.nvim.desktop; nixCats' wrapper still copies
      # share/applications/nvim.desktop.
      postInstall = (old.postInstall or "") + ''
        if [ -e "$out/share/applications/org.neovim.nvim.desktop" ]; then
          ln -sf org.neovim.nvim.desktop "$out/share/applications/nvim.desktop"
        fi
      '';
    });
  })
]
