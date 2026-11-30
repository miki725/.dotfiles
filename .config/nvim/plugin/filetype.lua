-- helm chart templates are go templates so yaml parser and yamlls report errors on every {{ }}.
-- only inside a chart: templates/ next to Chart.yaml. "helm" matches the treesitter parser name
local helm_template = function(path)
    local chart = path:match("^(.*)/templates/")
    if chart and vim.uv.fs_stat(chart .. "/Chart.yaml") then
        return "helm"
    end
end

vim.filetype.add({
    extension = {
        nc = "c",
        c42spec = "con4m",
        c4m = "con4m",
        ipynb = "ipynb",
        r2py = "python",
        -- native detect.tf reads content and usually returns terraform, but force it
        tf = "terraform",
        -- native maps tfvars to "terraform-vars" which breaks treesitter/LSP
        tfvars = "terraform",
        -- foo.Caddyfile; otherwise falls back to conf. "caddy" matches the treesitter parser name
        Caddyfile = "caddy",
    },
    filename = {
        Caddyfile = "caddy",
    },
    pattern = {
        -- Jinja2 templates: match the base extension before .j2
        -- note: vim.filetype.add wraps patterns with ^...$, so no trailing $ here
        [".*%.ini%.j2"] = "dosini",
        [".*%.ini%.tpl"] = "dosini",
        [".*%.sh%.j2"] = "sh",
        [".*%.toml%.j2"] = "toml",
        [".*%.ya?ml%.j2"] = "yaml",
        -- .envrc is native; .envrc.local etc. are not
        ["%.envrc%..*"] = "sh",
        -- .Makefile, .Makefile.local etc. are not native
        -- .*prefix required: [^/] makes has_slash=true so match runs against full path, not tail
        [".*%.Makefile[^/]*"] = "make",
        -- priority so these win over the yaml extension. falls through to yaml outside a chart
        [".*/templates/.*%.ya?ml"] = {
            helm_template,
            { priority = 10 },
        },
        [".*/templates/.*%.tpl"] = {
            helm_template,
            { priority = 10 },
        },
    },
})
