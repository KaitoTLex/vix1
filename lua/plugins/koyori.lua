return {
  "koyori.nvim",
  -- the flake turns this category off where koyori has no package (non-Linux)
  enabled = nixCats("koyori") == true,
  cmd = { "KoyoriNew", "KoyoriReopen", "KoyoriClaude" },
  keys = {
    {
      "<C-;>",
      function()
        require("koyori").toggle()
      end,
      -- unlike <C-k>, nothing in Vim, a shell or OpenCode uses <C-;>, so it can
      -- also hide koyori from inside its terminal
      mode = { "n", "t" },
      desc = "Toggle koyori",
    },
  },
  after = function()
    -- No `toggleterm`: koyori's ToggleTerm mode claims terminal 101, which is
    -- OpenCode's, so it opens in its own float. No `mappings`: they would replace
    -- OpenCode's <leader>oa, <leader>oe, go and <leader>slop.
    require("koyori").setup({})
  end,
}
