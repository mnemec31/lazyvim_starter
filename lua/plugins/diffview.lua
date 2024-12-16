return {
  "sindrets/diffview.nvim",
  cmd = { "DiffviewOpen", "DiffviewClose", "DiffviewToggleFiles", "DiffviewFocusFiles", "DiffviewFileHistory" },
  keys = {
    { "<leader>gdd", "<cmd>DiffviewOpen<cr>", desc = "Diffview: working tree vs HEAD" },
    { "<leader>gdc", "<cmd>DiffviewOpen HEAD~1..HEAD<cr>", desc = "Diffview: last commit" },
    { "<leader>gdh", "<cmd>DiffviewFileHistory<cr>", desc = "Diffview: repo history" },
    { "<leader>gdfh", "<cmd>DiffviewFileHistory %<cr>", desc = "Diffview: file history" },
    -- The local develop, kept fresh by pulling it; same base as review mode (<leader>gR in review.lua).
    -- --imply-local opens the HEAD side as the real file on disk, so LSP (gd, gr, hover) and editing work there.
    {
      "<leader>gdb",
      "<cmd>DiffviewOpen develop...HEAD --imply-local<cr>",
      desc = "Diffview: branch vs develop",
    },
    {
      "<leader>gdr",
      "<cmd>DiffviewFileHistory --range=develop...HEAD<cr>",
      desc = "Diffview: branch commits one by one",
    },
  },
}
