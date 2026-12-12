-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
-- Add any additional autocmds here

-- Disable a LazyVim built-in autocmd that resizes all splits at equal spacings
-- Disabled in favor of keep-split-ratio.nvim
vim.api.nvim_del_augroup_by_name("lazyvim_resize_splits")

local relnum_group = vim.api.nvim_create_augroup("VisualRelativeNumbers", { clear = true })

-- Enable relative line numbers when entering Visual Mode
vim.api.nvim_create_autocmd("ModeChanged", {
  group = relnum_group,
  pattern = "*:[vV\x16]*", -- \x16 represents Ctrl-V (Visual Block Mode)
  callback = function()
    if vim.wo.number then
      vim.wo.relativenumber = true
    end
  end,
})

-- Disable relative line numbers when leaving Visual Mode or the active window
vim.api.nvim_create_autocmd({ "ModeChanged", "WinLeave", "BufLeave" }, {
  group = relnum_group,
  pattern = { "[vV\x16]*:*", "*" },
  callback = function(ev)
    -- For ModeChanged, only trigger if the new mode is NOT a Visual Mode
    if ev.event == "ModeChanged" and vim.fn.mode():match("[vV\x16]") then
      return
    end
    if vim.wo.number then
      vim.wo.relativenumber = false
    end
  end,
})
