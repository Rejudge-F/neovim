return {
    "nvim-neo-tree/neo-tree.nvim",
    branch = "v3.x",
    cmd = { "Neotree" }, -- 添加懒加载：只在命令触发时加载
    keys = {
        { "<leader>n", mode = "n" },
    },
    dependencies = {
        "nvim-lua/plenary.nvim",
        "nvim-tree/nvim-web-devicons",
        "MunifTanjim/nui.nvim",
        "s1n7ax/nvim-window-picker",
    },
    config = function()
        -- 定义快捷键（在插件加载后）
        -- 在 neo-tree 内: 直接 :close 当前窗口 (避开 neo-tree 自身 close 路径里
        --   "没有 prior window 时光标仍停在 neo-tree, win_close 关不掉 last window"
        --   的边界情况)
        -- 在普通 buffer 内: 正常 toggle
        vim.keymap.set('n', '<leader>n', function()
            if vim.bo.filetype == "neo-tree" then
                -- 如果是 tab 内最后一个普通窗口, :close 会失败, 先跳到其他窗口
                local wins = vim.api.nvim_tabpage_list_wins(0)
                if #wins > 1 then
                    vim.cmd("close")
                else
                    vim.cmd("Neotree close")
                end
            else
                local current_win = vim.api.nvim_get_current_win()
                vim.cmd("Neotree toggle")
                vim.schedule(function()
                    if vim.api.nvim_win_is_valid(current_win) then
                        vim.api.nvim_set_current_win(current_win)
                    end
                end)
            end
        end, { noremap = true, silent = true, desc = "Toggle Neo-tree" })
        require("neo-tree").setup({
            close_if_last_window = true,
            popup_border_style = "rounded",
            enable_git_status = true,
            enable_diagnostics = true,
            enable_refresh_on_write = true, -- 保存文件时自动刷新
            open_files_do_not_replace_types = { "terminal", "trouble", "qf", "nofile", "notify", "quickfix", },
            event_handlers = {
                {
                    event = "neo_tree_buffer_enter",
                    handler = function()
                        vim.cmd("setlocal relativenumber")
                    end,
                },
                {
                    event = "git_event",
                    handler = function()
                        require("neo-tree.sources.manager").refresh("filesystem")
                    end,
                },
            },
            default_component_configs = {
                indent = {
                    indent_size = 2,
                    padding = 1,
                },
            },
            filesystem = {
                filtered_items = {
                    visible = false, -- 默认不显示隐藏文件
                    hide_dotfiles = true,
                    hide_gitignored = true,
                    hide_by_name = {
                        "__pycache__",
                        ".DS_Store",
                    },
                    always_show_by_pattern = {
                        ".gitignore",
                        "*codebase*",
                        ".venv",
                        "venv/",
                        "idl",
                        "output",
                        "output**",
                    },
                },
                follow_current_file = {
                    enabled = true, -- 自动跟随当前文件
                },
                hijack_netrw_behavior = "open_current",
                use_libuv_file_watcher = true,
                window = {
                    width = 30,
                    mappings = {
                        ["s"] = "",
                        ["<cr>"] = "open",
                        ["o"] = "open",
                        ["h"] = "close_node",  -- 折叠文件夹
                        ["l"] = "open",  -- 展开文件夹或打开文件
                        ["H"] = "toggle_hidden",  -- 切换显示隐藏文件
                        ["zh"] = "close_all_subnodes",  -- 递归折叠所有子节点（原 H 功能移到 zh）
                        ["L"] = function(state)
                            -- 递归展开所有子节点
                            local node = state.tree:get_node()
                            if node.type == "directory" then
                                require("neo-tree.sources.filesystem.commands").expand_all_nodes(state, node)
                            end
                        end,
                        ["w"] = "open_with_window_picker",  -- 使用窗口选择器打开文件
                        ["sv"] = "vsplit_with_window_picker",  -- 垂直分割并选择窗口
                        ["sp"] = "split_with_window_picker",   -- 水平分割并选择窗口
                        ["t"] = "open_tabnew",  -- 在新标签页打开
                        ["oc"] = "",
                        ["od"] = "",
                        ["om"] = "",
                        ["on"] = "",
                        ["os"] = "",
                    }
                },

            },
        })

        vim.g.neo_tree_window_picker_delay = 30 -- 毫秒

        -- 添加自动刷新命令：当焦点回到 nvim 时刷新 neo-tree 和 git 状态
        vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter" }, {
            pattern = "*",
            callback = function()
                if vim.fn.getcmdwintype() == "" then
                    vim.cmd("checktime")
                    -- 刷新 neo-tree 的 git 状态
                    local manager = require("neo-tree.sources.manager")
                    local state = manager.get_state("filesystem")
                    if state and state.tree then
                        manager.refresh("filesystem")
                    end
                end
            end,
        })

        -- 当检测到文件变化时，刷新 neo-tree
        vim.api.nvim_create_autocmd({ "FileChangedShellPost" }, {
            pattern = "*",
            callback = function()
                local manager = require("neo-tree.sources.manager")
                local state = manager.get_state("filesystem")
                if state and state.tree then
                    manager.refresh("filesystem")
                end
            end,
        })

        -- 定期刷新 git 状态（每 5 秒检查一次，只在 neo-tree 窗口打开时）
        local timer = vim.loop.new_timer()
        timer:start(5000, 5000, vim.schedule_wrap(function()
            local manager = require("neo-tree.sources.manager")
            local state = manager.get_state("filesystem")
            -- 只在 neo-tree 窗口打开时刷新
            if state and state.tree and vim.fn.bufwinnr("neo-tree") ~= -1 then
                manager.refresh("filesystem")
            end
        end))
    end
}
