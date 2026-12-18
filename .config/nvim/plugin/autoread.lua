-- reload buffers whose files change outside nvim (e.g. claude in another tmux pane).
-- unmodified buffers reload, modified ones get nvim's prompt to keep them or load the file.
-- reloads are undoable for files under 'undoreload' lines (default 10000).
-- since 0.13 file watchers trigger the reload immediately, including atomic saves (write + rename)
vim.o.autoread = true

vim.api.nvim_create_autocmd("FileChangedShellPost", {
    group = vim.api.nvim_create_augroup("autoread", { clear = true }),
    callback = function(args)
        local name = vim.fn.fnamemodify(args.file, ":~:.")
        vim.notify("reloaded " .. name .. " (u to undo)", vim.log.levels.INFO, { title = "File changed" })
    end,
})
