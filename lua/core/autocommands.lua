-- 离开 buffer 时静默保存——但跳过第三方插件/runtime 路径，避免误改源码
local lazy_path = vim.fn.stdpath("data") .. "/lazy/"
local site_path = vim.fn.stdpath("data") .. "/site/"
vim.api.nvim_create_autocmd("BufLeave", {
    callback = function(args)
        local name = vim.api.nvim_buf_get_name(args.buf)
        if name == "" then return end
        if name:find(lazy_path, 1, true) or name:find(site_path, 1, true) then return end
        if not vim.bo[args.buf].modifiable or vim.bo[args.buf].readonly then return end
        -- 护栏: buffer 内容为空但磁盘上文件非空时, 绝不写盘.
        -- 触发场景: 插件用 uri_to_bufnr()/bufadd() 造出未加载的空 buffer
        -- (lspsaga 处理 gd 结果、诊断映射都会), 或误操作清空了内容.
        -- 这里一旦 update 下去就是静默截断 —— 实测把 608 行的 go.mod 写成 0 字节,
        -- 进而让 gopls 报 `no module path`, 整个工程的跳转/补全全废.
        if not vim.api.nvim_buf_is_loaded(args.buf) then return end
        local lines = vim.api.nvim_buf_get_lines(args.buf, 0, -1, false)
        local empty = #lines == 0 or (#lines == 1 and lines[1] == "")
        if empty and (vim.uv.fs_stat(name) or { size = 0 }).size > 0 then
            vim.notify(("已跳过自动保存: %s (buffer 为空但磁盘非空)"):format(vim.fn.fnamemodify(name, ":~:.")),
                vim.log.levels.WARN)
            return
        end
        pcall(vim.cmd, "silent! update")
    end,
    desc = "Auto-save buffer on leave (skip third-party plugin sources)",
})

-- 恢复光标到上次离开文件时的位置（替代 nvim-lastplace）
local lastplace_ignore_buftype = { quickfix = true, nofile = true, help = true }
local lastplace_ignore_filetype = { gitcommit = true, gitrebase = true, svn = true, hgcommit = true }
vim.api.nvim_create_autocmd("BufReadPost", {
    callback = function(args)
        if lastplace_ignore_buftype[vim.bo[args.buf].buftype] then return end
        if lastplace_ignore_filetype[vim.bo[args.buf].filetype] then return end
        local mark = vim.api.nvim_buf_get_mark(args.buf, '"')
        local line_count = vim.api.nvim_buf_line_count(args.buf)
        if mark[1] > 0 and mark[1] <= line_count then
            pcall(vim.api.nvim_win_set_cursor, 0, mark)
            -- 展开折叠以确保光标可见
            vim.cmd("normal! zv")
        end
    end,
    desc = "Restore cursor to last position",
})

-- 当焦点回到 Neovim 时检查文件变化
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter", "CursorHold" }, {
    callback = function()
        if vim.fn.mode() ~= 'c' then
            vim.cmd('checktime')
        end
    end,
})

-- 外部工具 (Claude 等) 改了后台 buffer 的文件时, 上面的 checktime 只在聚焦/
-- 空闲 (updatetime 2s) 时才跑, 中间有窗口期: gopls 对"已打开"的文件信任
-- nvim 的内存副本而非磁盘, 于是别的 buffer 跨文件引用这个还没重载的旧副本就
-- 报 lsp error. 这里给每个真实文件 buffer 挂 libuv fs_event, 磁盘一变立即
-- 对该 buffer 跑 checktime, 把新内容读进来并经 didChange 同步给 gopls.
-- 没装 watchman/fswatch, 用内置 fs_event 即可; macOS 上 fs_event 对单文件生效.
local function watch_buf(buf)
    if not vim.api.nvim_buf_is_valid(buf) then return end
    if vim.b[buf]._fswatch then return end
    local name = vim.api.nvim_buf_get_name(buf)
    if name == "" then return end
    if (vim.bo[buf].buftype or "") ~= "" then return end -- 只看真实文件
    local handle = vim.uv.new_fs_event()
    if not handle then return end
    vim.b[buf]._fswatch = true
    local ok = pcall(function()
        handle:start(name, {}, vim.schedule_wrap(function(err)
            handle:stop()
            vim.b[buf]._fswatch = nil
            if err then return end
            if vim.api.nvim_buf_is_valid(buf) and vim.fn.mode() ~= 'c' then
                vim.api.nvim_buf_call(buf, function() vim.cmd('checktime') end)
            end
            -- rename/原子写 (多数编辑器都是写临时文件再 rename) 后原 inode 的
            -- watch 会失效, 必须重挂.
            if vim.api.nvim_buf_is_valid(buf) then watch_buf(buf) end
        end))
    end)
    if not ok then
        handle:stop()
        vim.b[buf]._fswatch = nil
    end
end
vim.api.nvim_create_autocmd({ "BufReadPost", "BufNewFile" }, {
    callback = function(args) watch_buf(args.buf) end,
    desc = "Watch file on disk and reload buffer immediately on external change",
})

-- LSP $/progress -> Nvim 0.12 progress-message 桥接
-- 让 vim.ui.progress_status() 能拿到 LSP 进度，供 lualine 等显示
-- 参考: :help LspProgress
vim.api.nvim_create_autocmd("LspProgress", {
    callback = function(ev)
        local value = ev.data and ev.data.params and ev.data.params.value
        if type(value) ~= "table" then return end
        local client = vim.lsp.get_client_by_id(ev.data.client_id)
        vim.api.nvim_echo({ { value.message or (value.kind == "end" and "done" or "") } }, false, {
            id = "lsp." .. ev.data.client_id,
            kind = "progress",
            source = client and client.name or "vim.lsp",
            title = value.title,
            status = value.kind ~= "end" and "running" or "success",
            percent = value.percentage,
        })
    end,
    desc = "Bridge LSP $/progress to Nvim progress messages",
})

vim.cmd [[filetype plugin indent on]]
vim.cmd [[highlight ColorColumn ctermbg=233]]

-- ============================================================================
-- 预加载常用插件（在启动完成后的空闲时间）
-- ============================================================================
-- 策略：启动时按需加载（keys/cmd），启动后后台预加载，使用时零延迟
vim.api.nvim_create_autocmd("User", {
    pattern = "VeryLazy",
    callback = function()
        -- 延迟 200ms，确保启动完全完成，然后在后台预加载常用插件
        vim.defer_fn(function()
            -- 使用 lazy.nvim 的 API 来加载插件
            local lazy = require("lazy")

            -- 预加载插件列表（使用 lazy.nvim 的插件名）
            local preload_plugins = {
                "telescope.nvim",  -- Telescope
                "neo-tree.nvim",   -- Neo-tree
                "toggleterm.nvim", -- ToggleTerm
                "trouble.nvim",    -- Trouble
            }

            for _, plugin_name in ipairs(preload_plugins) do
                -- 使用 lazy.load 加载插件，这会触发插件的完整加载流程
                pcall(lazy.load, { plugins = { plugin_name } })
            end

            -- 可选：预加载后输出调试信息
            -- vim.notify("常用插件预加载完成", vim.log.levels.DEBUG)
        end, 200) -- 启动后 200ms 开始预加载
    end,
})

-- ============================================================================
-- 输入法自动切换：进入 normal 模式时切英文，避免命令被输入法吃掉
-- 依赖 im-select（macOS 本机已装）；插入模式不做任何干预
-- 远端 (devbox 等 Linux) 上没有 im-select，jobstart 传不可执行的命令会直接抛
-- E475，每次 InsertLeave 都弹一次，所以这里先探测再注册。
-- ============================================================================
if vim.fn.executable("im-select") == 1 then
    vim.api.nvim_create_autocmd("InsertLeave", {
        callback = function()
            vim.fn.jobstart({ "im-select", "com.apple.keylayout.ABC" }, { detach = true })
        end,
        desc = "IM: switch to English in normal mode",
    })
end
