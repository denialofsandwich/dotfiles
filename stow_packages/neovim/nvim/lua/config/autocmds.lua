-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
-- Add any additional autocmds here

-- Disable a LazyVim built-in autocmd that resizes all splits at equal spacings
-- Disabled in favor of keep-split-ratio.nvim
vim.api.nvim_del_augroup_by_name("lazyvim_resize_splits")
