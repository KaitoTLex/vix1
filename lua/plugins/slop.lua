return {
  "opencode-nvim",
  after = function()
    require("lz.n").trigger_load("toggleterm.nvim")
    local opencode_terminal = require("toggleterm.terminal").Terminal:new({
      cmd = "opencode",
      count = 101,
      direction = "float",
      display_name = "opencode",
      hidden = true,
    })

    ---@type opencode.Opts
    local opts = require("opencode.config").opts
    opts.server.start = function()
      opencode_terminal:open()
    end

    vim.o.autoread = true -- Required for `opts.events.reload`

    -- Recommended/example keymaps
    vim.keymap.set({ "n", "x" }, "<Leader>oa", function()
      require("opencode").ask("@this: ")
    end, { desc = "Ask opencode…" })
    vim.keymap.set({ "n", "x" }, "<Leader>oe", function()
      require("opencode").select()
    end, { desc = "Execute opencode action…" })

    local function toggle_opencode()
      opencode_terminal:toggle()
    end

    -- A terminal-mode <Leader> mapping makes Neovim pause after every Space
    -- typed into OpenCode while it waits to see whether <Leader>slop follows.
    vim.keymap.set("n", "<Leader>slop", toggle_opencode, { desc = "Toggle opencode" })
    vim.keymap.set({ "n", "t" }, "<C-.>", toggle_opencode, { desc = "Toggle opencode" })
    -- Normal mode only: in Insert and Cmdline mode <C-k> enters a digraph, and in
    -- a terminal it is OpenCode's (and the shell's) delete-to-end-of-line.
    vim.keymap.set("n", "<C-k>", toggle_opencode, { desc = "Toggle opencode" })

    vim.keymap.set({ "n", "x" }, "go", function()
      -- trailing "..." opens ask() first: a bare prompt would submit immediately
      return require("opencode").operator("@this ...")
    end, { desc = "Ask opencode about range", expr = true })
    vim.keymap.set("n", "goo", function()
      return require("opencode").operator("@this ...") .. "_"
    end, { desc = "Ask opencode about line", expr = true })

    -- You may want these if you use the opinionated `<C-a>` and `<C-x>` keymaps above — otherwise consider `<leader>o…` (and remove terminal mode from the `toggle` keymap)
    vim.keymap.set("n", "+", "<C-a>", { desc = "Increment under cursor", noremap = true })
    vim.keymap.set("n", "-", "<C-x>", { desc = "Decrement under cursor", noremap = true })
  end,
}
