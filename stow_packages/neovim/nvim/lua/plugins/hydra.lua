return {
  {
    "nvimtools/hydra.nvim",
    config = function()
      local Hydra = require("hydra")
      Hydra({
        name = "Window Resize",
        mode = "n",
        body = "<leader>wr",
        heads = {
          { "<Up>", "<cmd>resize +1<cr>" },
          { "<Down>", "<cmd>resize -1<cr>" },
          { "<Left>", "<cmd>vertical resize -1<cr>" },
          { "<Right>", "<cmd>vertical resize +1<cr>" },
          { "<Esc>", nil, { exit = true } },
        },
      })
    end,
  },
}
