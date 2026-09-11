return {
    "voldikss/vim-translator",
    -- 延迟加载：只在需要时加载（通过 keys 触发）
    cmd = { "Translate", "TranslateW", "TranslateR", "TranslateX", "TranslateH", "TranslateL" },
    keys = {
        -- 普通模式：翻译光标下的单词；可视模式：翻译选区（`:` 才能带上 '<,'> range）
        { "<leader>tl", "<Cmd>TranslateW<CR>", mode = "n", desc = "Translate word under cursor" },
        { "<leader>tl", ":TranslateW<CR>",     mode = "x", desc = "Translate selection", silent = true },
    },
    init = function()
        vim.g.translator_target_lang = "zh"
        vim.g.translator_source_lang = "auto"
        vim.g.translator_default_engines = { "bing", "haici" }
        vim.g.translator_window_type = "popup"
        vim.g.translator_window_max_width = 0.6
        vim.g.translator_window_max_height = 0.6
    end,
}
