return {
    "kevinhwang91/nvim-ufo",
    event = "BufReadPost", -- 读取文件后才加载
    dependencies = {
        "kevinhwang91/promise-async",
    },
    config = function()
        -- 大 foldlevel 是 ufo 的要求（foldmethod=manual 的限制）
        vim.opt.foldcolumn = "auto:1" -- 视野内无折叠时整列不占宽度
        vim.opt.foldlevel = 99
        vim.opt.foldlevelstart = 99   -- 默认全部展开
        vim.opt.foldenable = true

        -- 折叠列只在「已收起」时显示 󰅂，展开标记与区间延续线一律留白
        -- 用 nr2char 写码点，避免 Nerd Font 字形在编辑/传输中被破坏（每项必须恰好 1 个字符）
        vim.opt.fillchars:append({
            foldclose = vim.fn.nr2char(0xF0142), -- 󰅂 nf-md-chevron_right
            foldopen = " ",                      -- 隐藏展开态的 󰅀
            foldsep = " ",                       -- 隐藏折叠区间内的 │
            fold = " ",
            foldinner = " ",                     -- 隐藏列宽不足时的层级数字（如 2）

        -- 折叠列去背景: 空白列不可见（auto:1 在视野内无折叠时本就收缩为 0 宽，
        -- 全展开时保留的 1 格也因此隐形，仅收起处留下无底的 󰅂）
        vim.api.nvim_set_hl(0, "FoldColumn", { bg = "none" })
        })

        -- 折叠行样式: 保留原始代码 + 尾部追加 ⋯ (N lines)
        local function fold_virt_text_handler(virtText, lnum, endLnum, width, truncate)
            local newVirtText = {}
            local suffix = (" ⋯ (%d lines)"):format(endLnum - lnum)
            local sufWidth = vim.fn.strdisplaywidth(suffix)
            local targetWidth = width - sufWidth
            local curWidth = 0
            for _, chunk in ipairs(virtText) do
                local chunkText = chunk[1]
                local chunkWidth = vim.fn.strdisplaywidth(chunkText)
                if targetWidth > curWidth + chunkWidth then
                    table.insert(newVirtText, chunk)
                else
                    -- 超出窗口宽度则截断，并补齐空格保证后缀不错位
                    chunkText = truncate(chunkText, targetWidth - curWidth)
                    table.insert(newVirtText, { chunkText, chunk[2] })
                    chunkWidth = vim.fn.strdisplaywidth(chunkText)
                    if curWidth + chunkWidth < targetWidth then
                        suffix = suffix .. (" "):rep(targetWidth - curWidth - chunkWidth)
                    end
                    break
                end
                curWidth = curWidth + chunkWidth
            end
            table.insert(newVirtText, { suffix, "Comment" })
            return newVirtText
        end

        require("ufo").setup({
            provider_selector = function(bufnr, filetype, buftype)
                -- ufo 只支持 {main, fallback} 两个: 优先 LSP 折叠区间，无 LSP 时按缩进兜底
                return { "lsp", "indent" }
            end,
            fold_virt_text_handler = fold_virt_text_handler,
        })

        -- ufo 的开合 API 不会改变 foldlevel，须覆盖内建 zR/zM/zr/zm
        vim.keymap.set("n", "zR", require("ufo").openAllFolds)
        vim.keymap.set("n", "zM", require("ufo").closeAllFolds)
        vim.keymap.set("n", "zr", require("ufo").openFoldsExceptKinds)
        vim.keymap.set("n", "zm", require("ufo").closeFoldsWith)
    end,
}
