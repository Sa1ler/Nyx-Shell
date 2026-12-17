require "nvchad.mappings"

-- add yours here

local map = vim.keymap.set

map("n", ";", ":", { desc = "CMD enter command mode" })
map("i", "jk", "<ESC>")

local map = vim.keymap.set

-- Сохранение
map("n", "<C-s>", "<cmd>w<CR>", { desc = "Save file" })
map("i", "<C-s>", "<Esc><cmd>w<CR>", { desc = "Save file" })

-- Выделить всё
map("n", "<C-a>", "ggVG", { desc = "Select all" })
map("i", "<C-a>", "<Esc>ggVG", { desc = "Select all" })

-- Копирование
map("v", "<C-c>", '"+y', { desc = "Copy" })

-- Вставка
map("n", "<C-v>", '"+p', { desc = "Paste" })
map("i", "<C-v>", '<C-r>+', { desc = "Paste" })
map("v", "<C-v>", '"+p', { desc = "Paste" })

-- Вырезание
map("v", "<C-x>", '"+d', { desc = "Cut" })
map("n", "<C-x>", '"+dd', { desc = "Cut line" })
map("i", "<C-x>", '<Esc>"+ddi', { desc = "Cut line" })

-- map({ "n", "i", "v" }, "<C-s>", "<cmd> w <cr>")
