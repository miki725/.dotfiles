-- rounded virtual text pill like tiny-inline-diagnostic "modern" preset
local function blame_pill(text)
    return {
        { "    " },
        { "\u{e0b6}", "GitSignsCurrentLineBlameEdge" }, -- 
        { "\u{f417} " .. text, "GitSignsCurrentLineBlame" }, -- 
        { "\u{e0b4}", "GitSignsCurrentLineBlameEdge" }, -- 
    }
end

return {
    {
        "lewis6991/gitsigns.nvim",
        dependencies = {
            "nvim-lua/plenary.nvim",
        },
        opts = {
            signs = {
                add = { text = "│" },
                change = { text = "│" },
                delete = { text = "_" },
                topdelete = { text = "‾" },
                changedelete = { text = "~" },
                untracked = { text = "┆" },
            },
            signcolumn = true, -- Toggle with `:Gitsigns toggle_signs`
            numhl = false, -- Toggle with `:Gitsigns toggle_numhl`
            linehl = false, -- Toggle with `:Gitsigns toggle_linehl`
            word_diff = false, -- Toggle with `:Gitsigns toggle_word_diff`
            watch_gitdir = { interval = 1000, follow_files = true },
            attach_to_untracked = true,
            current_line_blame = false, -- Toggle with `:Gitsigns toggle_current_line_blame`
            current_line_blame_opts = {
                virt_text = true,
                virt_text_pos = "eol", -- 'eol' | 'overlay' | 'right_align'
                delay = 1000,
                ignore_whitespace = false,
            },
            -- same rounded pill as tiny-inline-diagnostic. colors in monokai.lua
            current_line_blame_formatter = function(_, info)
                local time = require("gitsigns.util").get_relative_time(info.author_time)
                return blame_pill(("%s, %s - %s"):format(info.author, time, info.summary))
            end,
            current_line_blame_formatter_nc = function()
                return blame_pill("Not committed yet")
            end,
            sign_priority = 6,
            update_debounce = 100,
            status_formatter = nil, -- Use default
            max_file_length = 10000,
            preview_config = {
                -- Options passed to nvim_open_win
                border = "single",
                style = "minimal",
                relative = "cursor",
                row = 0,
                col = 1,
            },
            on_attach = function(bufnr)
                local gs = package.loaded.gitsigns

                local function map(mode, l, r, opts)
                    opts = opts or {}
                    opts.buffer = bufnr
                    vim.keymap.set(mode, l, r, opts)
                end

                -- Navigation
                local function nav(key, direction, target, desc)
                    map("n", key, function()
                        gs.nav_hunk(direction, { target = target })
                    end, { desc = desc })
                end
                nav("]h", "next", "all", "Goto next git hunk, staged or unstaged [GitSigns]")
                nav("[h", "prev", "all", "Goto previous git hunk, staged or unstaged [GitSigns]")
                nav("]H", "next", "unstaged", "Goto next unstaged git hunk [GitSigns]")
                nav("[H", "prev", "unstaged", "Goto previous unstaged git hunk [GitSigns]")

                -- Actions
                -- stage_hunk on a staged hunk unstages it
                map("n", "<leader>hs", gs.stage_hunk, { desc = "Stage/unstage hunk [GitSigns]" })
                map("n", "<leader>hr", gs.reset_hunk, { desc = "Reset Hunk [GitSigns]" })
                map("v", "<leader>hs", function()
                    gs.stage_hunk({ vim.fn.line("."), vim.fn.line("v") })
                end, { desc = "Stage selection [GitSigns]" })
                map("v", "<leader>hr", function()
                    gs.reset_hunk({ vim.fn.line("."), vim.fn.line("v") })
                end, { desc = "Reset selection [GitSigns]" })
                map("n", "<leader>hS", gs.stage_buffer, { desc = "Stage buffer [GitSigns]" })
                map("n", "<leader>hu", gs.stage_hunk, { desc = "Unstage hunk under cursor [GitSigns]" })
                map("n", "<leader>hR", gs.reset_buffer, { desc = "Reset buffer [GitSigns]" })
                map("n", "<leader>hp", gs.preview_hunk, { desc = "Preview hunk diff [GitSigns]" })
                map("n", "<leader>hb", function()
                    gs.blame_line({ full = true })
                end, { desc = "Show git blame for line [GitSigns]" })
                Snacks.toggle
                    .new({
                        id = "git_blame",
                        name = "current line blames [GitSigns]",
                        get = function()
                            return require("gitsigns.config").config.current_line_blame
                        end,
                        set = gs.toggle_current_line_blame,
                    })
                    :map("<leader>tb", { buffer = bufnr })
                map("n", "<leader>hd", gs.diffthis, { desc = "Diff buffer against git index [GitSigns]" })
                map("n", "<leader>hD", function()
                    gs.diffthis("~")
                end, { desc = "Diff buffer against last commit [GitSigns]" })
                -- deleted lines of all hunks in buffer as virtual lines.
                -- gitsigns deprecated toggle_deleted/show_deleted for preview_hunk_inline (<leader>hi)
                -- which only shows hunk under cursor until it moves. kept as nothing else renders
                -- them buffer-wide with syntax highlighting. if gitsigns removes it, delete this toggle
                Snacks.toggle
                    .new({
                        id = "git_deleted",
                        name = "showing deleted lines [GitSigns]",
                        get = function()
                            return require("gitsigns.config").config.show_deleted
                        end,
                        set = gs.toggle_deleted,
                    })
                    :map("<leader>tD", { buffer = bufnr })
                map("n", "<leader>hi", gs.preview_hunk_inline, { desc = "Preview hunk inline [GitSigns]" })

                -- Text object
                map({ "o", "x" }, "ih", ":<C-U>Gitsigns select_hunk<CR>", { desc = "Select hunk [GitSigns]" })
            end,
        },
    },
}
