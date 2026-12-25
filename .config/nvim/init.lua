local o = vim.opt
local g = vim.g
local km = vim.keymap.set
local cache_path = os.getenv "XDG_CACHE_HOME" or vim.fn.stdpath "cache"
local data_path = os.getenv "XDG_DATA_HOME" or vim.fn.stdpath "data"

-- settings
o.syntax = "on"
o.nu = true
o.rnu = true

o.tabstop = 2
o.softtabstop = 2
o.shiftwidth = 2
o.expandtab = true
o.smartindent = true

o.swapfile = false
o.backup = true
o.backupcopy = "yes"
o.backupdir = cache_path .. "/nvim/backup"
o.undodir = cache_path .. "/nvim/undodir"
o.undofile = true

o.scrolloff = 10
o.wrap = false
o.updatetime = 50
o.colorcolumn = "80"
o.cursorline = true
o.signcolumn = "yes"
o.guicursor = "n-v-c:block-Cursor,i-ci:ver25"

-- remaps
g.mapleader = " "
g.localleader = "\\"

km({ "n", "v" }, "<leader>y", [["+y]])
km("n", "<leader>Y", [["+Y]])
km("n", "<leader>P", [["+p]])

km("v", "J", ":m '>+1<CR>gv=gv")
km("v", "K", ":m '<-2<CR>gv=gv")

km("n", "H", [[:bnext<CR>]])
km("n", "L", [[:bprev<CR>]])
km("n", "<leader>bd", [[:bdelete<cr>]])

km("n", "<leader><leader>", [[:so %<cr>]])
km("v", "<leader><leader>", [[:so<cr>]])

-- autocmd
vim.api.nvim_create_autocmd("TextYankPost", {
  desc = "highlight when yanking text",
  group = vim.api.nvim_create_augroup("nvim-highlight-yank", { clear = true }),
  callback = function()
    vim.highlight.on_yank()
  end,
})

-- utils
local function clean_packages()
  local unused_plugins = {}

  for _, plugin in ipairs(vim.pack.get()) do
    if not plugin.active then
      table.insert(unused_plugins, plugin.spec.name)
    end
  end

  if #unused_plugins == 0 then
    print "No unused plugins."
    return
  end

  print "Unused plugins:"
  print(table.concat(unused_plugins, "\n"))

  if vim.fn.confirm("Remove unused plugins?", "&Yes\n&No", 2) == 1 then
    vim.pack.del(unused_plugins)
  end
end

local function update_packages()
  clean_packages()
  vim.pack.update()
end

km("n", "<leader>pc", clean_packages)
km("n", "<leader>pu", update_packages)

-- Third Party Plugins

-- theme
vim.pack.add {
  "https://github.com/ellisonleao/gruvbox.nvim",
}
require("gruvbox").setup()
vim.cmd [[ colo gruvbox ]]

-- note taking
vim.pack.add { "https://github.com/vimwiki/vimwiki" }
vim.cmd [[ let g:vimwiki_list = [{'path': '~/Dropbox/Notes', 'syntax': 'markdown', 'ext': 'md'}] ]]

-- csvview
vim.pack.add { "https://github.com/hat0uma/csvview.nvim" }
require("csvview").setup {
  parser = { comments = { "#", "//" } },
  keymaps = {
    textobject_field_inner = { "if", mode = { "o", "x" } },
    textobject_field_outer = { "af", mode = { "o", "x" } },
    jump_next_field_end = { "<Tab>", mode = { "n", "v" } },
    jump_prev_field_end = { "<S-Tab>", mode = { "n", "v" } },
    jump_next_row = { "<Enter>", mode = { "n", "v" } },
    jump_prev_row = { "<S-Enter>", mode = { "n", "v" } },
  },
}

-- syntax highlighting
vim.pack.add {
  {
    src = "https://github.com/nvim-treesitter/nvim-treesitter",
    version = "main",
  },
}

local ts = require "nvim-treesitter"
ts.setup {}

local installing = {}

vim.api.nvim_create_autocmd("FileType", {
  callback = function(args)
    local buf = args.buf
    local lang = vim.treesitter.language.get_lang(args.match)
    if not lang then
      return
    end

    -- highlight.disable: skip big files
    local ok, stats = pcall(vim.uv.fs_stat, vim.api.nvim_buf_get_name(buf))
    if ok and stats and stats.size > 100 * 1024 then
      vim.notify(
        "File larger than 100KB treesitter disabled for performance",
        vim.log.levels.WARN,
        { title = "Treesitter" }
      )
      return
    end

    local function start()
      if not vim.api.nvim_buf_is_valid(buf) then
        return
      end
      -- highlight.enable
      if pcall(vim.treesitter.start, buf, lang) then
        -- indent.enable
        vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
        -- additional_vim_regex_highlighting = { "markdown" }
        if lang == "markdown" then
          vim.bo[buf].syntax = "on"
        end
      end
    end

    local loaded_ok, loaded = pcall(vim.treesitter.language.add, lang)
    if loaded_ok and loaded then
      start()
    elseif
      not installing[lang] and vim.list_contains(ts.get_available(), lang)
    then
      installing[lang] = true
      ts.install({ lang }):await(vim.schedule_wrap(function()
        installing[lang] = nil
        start()
      end))
    end
  end,
})

-- snacks - Qol tools
vim.pack.add {
  "https://github.com/nvim-lua/plenary.nvim",
  "https://github.com/folke/todo-comments.nvim",
  "https://github.com/folke/snacks.nvim",
}

require("todo-comments").setup {}

local snacks = require "snacks"

snacks.setup {
  notifier = {
    enabled = true,
    timeout = 3000,
  },
  input = { enabled = true },
  picker = {
    enabled = true,
    win = {
      input = {
        keys = {
          ["<c-l>"] = { "opencode_send", mode = { "n", "i" } },
        },
      },
      list = {
        keys = {
          ["<c-l>"] = { "opencode_send", mode = { "n", "i" } },
        },
      },
    },
    actions = {
      opencode_send = function(picker)
        local selected = picker:selected { fallback = true }
        picker:close()

        local items = vim.tbl_map(function(item)
          if item.file then
            local path = vim.fn.fnamemodify(item.file, ":.")
            if item.pos then
              return string.format("@%s:%d", path, item.pos[1])
            end
            return "@" .. path
          end
          return item.text
        end, selected)

        require("opencode").prompt(table.concat(items, " ") .. " ")
      end,
    },
  },
}

km("n", "<leader>ff", snacks.picker.files, { desc = "Find Files" })
km("n", "<leader>fb", snacks.picker.buffers, { desc = "Find Buffer" })
km("n", "<leader>fg", snacks.picker.git_files, { desc = "Git Files" })
km("n", "<leader>fl", snacks.picker.grep, { desc = "Grep word" })
km({ "n", "x" }, "<leader>fw", snacks.picker.grep_word, { desc = "Grep word" })
km("n", "<leader>ft", function()
  snacks.picker.todo_comments { keywords = { "TODO", "FIX", "FIXME", "HACK" } }
end, { desc = "Todo/Fix/Hack" })
km(
  { "n", "t" },
  "<leader>tt",
  snacks.terminal.toggle,
  { desc = "Toggle terminal" }
)
km("n", "<leader>fh", snacks.picker.help, { desc = "Help Pages" })
km("n", "<leader>fm", snacks.picker.man, { desc = "Man Pages" })

-- essentials

vim.pack.add {
  "https://github.com/joosepalviste/nvim-ts-context-commentstring",
  "https://github.com/windwp/nvim-autopairs",
  "https://github.com/windwp/nvim-ts-autotag",
  "https://github.com/nvim-mini/mini.surround",
  "https://github.com/nvim-mini/mini.icons",
}

require("ts_context_commentstring").setup { enable_autocmd = false }

local get_option = vim.filetype.get_option
vim.filetype.get_option = function(filetype, option)
  return option == "commentstring"
      and require("ts_context_commentstring.internal").calculate_commentstring()
    or get_option(filetype, option)
end

require("nvim-autopairs").setup {}
require("nvim-ts-autotag").setup {}
require("mini.surround").setup {}

--- find and replace
vim.pack.add { "https://github.com/MagicDuck/grug-far.nvim" }
km("n", "<leader>F", function()
  require("grug-far").toggle_instance {
    instanceName = "far",
    staticTitle = "Find and Replace",
  }
end)

--- colorizer
vim.pack.add { "https://github.com/brenoprata10/nvim-highlight-colors" }
o.termguicolors = true
require("nvim-highlight-colors").setup {}

-- file explorer
vim.pack.add { "https://github.com/stevearc/oil.nvim" }
require("oil").setup {
  columns = { "icon", "permissions", "size", "mtime" },
  delete_to_trash = true,
  constrain_cursor = "editable",
  watch_for_changes = false,
  default_file_explorer = false,
  keymaps = {
    ["<C-d>"] = {
      desc = "Drag file(s) with dragon",
      mode = { "n", "v" },
      callback = function()
        local oil = require "oil"
        local dir = oil.get_current_dir()
        if not dir then
          return
        end

        local start_line = vim.fn.line "."
        local end_line = start_line
        local mode = vim.fn.mode()
        if mode == "v" or mode == "V" then
          start_line = vim.fn.line "v"
          if start_line > end_line then
            start_line, end_line = end_line, start_line
          end
          vim.api.nvim_feedkeys(
            vim.api.nvim_replace_termcodes("<Esc>", true, false, true),
            "n",
            false
          )
        end

        local paths = {}
        for lnum = start_line, end_line do
          local entry = oil.get_entry_on_line(0, lnum)
          if entry then
            table.insert(paths, dir .. entry.name)
          end
        end

        if #paths > 0 then
          local cmd = { "dragon-drop", "--and-exit" }
          vim.list_extend(cmd, paths)
          vim.fn.jobstart(cmd, { detach = true })
        end
      end,
    },
  },
}

km("n", "-", "<CMD>Oil<CR>", { desc = "Open parent directory" })
km("n", "<leader>-", "<CMD>Oil<CR>", { desc = "Open parent directory" })

-- git integration
vim.pack.add {
  "https://github.com/NeogitOrg/neogit",
  "https://github.com/nvim-mini/mini.diff",
}
require("mini.diff").setup()
km("n", "<leader>dv", MiniDiff.toggle_overlay, { desc = "Diffview toggle" })
km("n", "<leader>gg", "<cmd>Neogit<cr>", { desc = "Open Neogit UI" })

-- db integration
vim.pack.add {
  "https://github.com/tpope/vim-dadbod",
  "https://github.com/kristijanhusak/vim-dadbod-ui",
  "https://github.com/kristijanhusak/vim-dadbod-completion",
}
g.db_ui_use_nerd_fonts = 1
g.db_ui_save_location = cache_path .. "/nvim/dbui"

-- completion and snippets
vim.pack.add {
  "https://github.com/L3MON4D3/LuaSnip",
  "https://github.com/rafamadriz/friendly-snippets",
  {
    src = "https://github.com/saghen/blink.cmp",
    version = vim.version.range "1.*",
  },
}

require("luasnip.loaders.from_vscode").lazy_load()
require("luasnip").setup()

require("blink.cmp").setup {
  appearance = { nerd_font_variant = "mono" },
  keymap = { preset = "default" },
  snippets = { preset = "luasnip" },
  completion = {
    trigger = {
      show_on_blocked_trigger_characters = {}, -- or remove '!' if blocked
      show_on_x_blocked_trigger_characters = {},
    },
    documentation = { auto_show = true },
    menu = {
      draw = {
        components = {
          -- customize the drawing of kind icons
          kind_icon = {
            text = function(ctx)
              -- default kind icon
              local icon = ctx.kind_icon
              -- if LSP source, check for color derived from documentation
              if ctx.item.source_name == "LSP" then
                local color_item = require("nvim-highlight-colors").format(
                  ctx.item.documentation,
                  { kind = ctx.kind }
                )
                if color_item and color_item.abbr ~= "" then
                  icon = color_item.abbr
                end
              end
              return icon .. ctx.icon_gap
            end,
            highlight = function(ctx)
              -- default highlight group
              local highlight = "BlinkCmpKind" .. ctx.kind
              -- if LSP source, check for color derived from documentation
              if ctx.item.source_name == "LSP" then
                local color_item = require("nvim-highlight-colors").format(
                  ctx.item.documentation,
                  { kind = ctx.kind }
                )
                if color_item and color_item.abbr_hl_group then
                  highlight = color_item.abbr_hl_group
                end
              end
              return highlight
            end,
          },
        },
      },
    },
  },
  sources = {
    default = { "lsp", "path", "snippets", "buffer" },
    per_filetype = {
      sql = { "snippets", "dadbod", "buffer" },
      opencode_ask = { "lsp", "buffer" },
    },
    providers = {
      dadbod = {
        name = "Dadbod",
        module = "vim_dadbod_completion.blink",
      },
    },
  },
  fuzzy = { implementation = "prefer_rust_with_warning" },
}

-- LSP
vim.pack.add {
  "https://github.com/mason-org/mason.nvim",
  "https://github.com/mason-org/mason-lspconfig.nvim",
  "https://github.com/WhoIsSethDaniel/mason-tool-installer.nvim",
  "https://github.com/neovim/nvim-lspconfig",
}

vim.diagnostic.config {
  severity_sort = true,
  float = { border = "rounded", source = "if_many" },
  underline = { severity = vim.diagnostic.severity.ERROR },
  virtual_text = {
    source = "if_many",
    spacing = 2,
    format = function(diagnostic)
      return diagnostic.message
    end,
  },
}

vim.api.nvim_create_autocmd("LspAttach", {
  group = vim.api.nvim_create_augroup("nvim-lsp-attach", { clear = true }),
  callback = function(event)
    local map = function(keys, func, desc, mode)
      mode = mode or "n"
      km(mode, keys, func, { buffer = event.buf, desc = "LSP: " .. desc })
    end

    -- pickers
    map("<leader>fd", snacks.picker.diagnostics, "Project Diagnostics")
    map("<leader>fD", snacks.picker.diagnostics_buffer, "Buffer Diagnostics")
    map("gd", snacks.picker.lsp_definitions, "Goto Definition")
    map("gr", snacks.picker.lsp_references, "References")
    map("gt", snacks.picker.lsp_type_definitions, "Goto Type Definition")
    map("gI", snacks.picker.lsp_implementations, "Goto Implementation")
    map("<leader>ds", snacks.picker.lsp_symbols, "Document Symbols")
    map("<leader>ws", snacks.picker.lsp_workspace_symbols, "Workspace Symbols")

    -- Other
    map("gD", vim.lsp.buf.declaration, "Goto Declaration")
    map("K", vim.lsp.buf.hover, "Hover Documentation")
    map("<leader>rn", vim.lsp.buf.rename, "Rename")
    map("<leader>ca", vim.lsp.buf.code_action, "Code Action", { "n", "x" })
    map("<leader>do", vim.diagnostic.open_float, "Diagnostic Open")

    local function yank_diagnostic_under_cursor()
      local diagnostics =
        vim.diagnostic.get(0, { lnum = vim.api.nvim_win_get_cursor(0)[1] - 1 })
      if #diagnostics > 0 then
        vim.fn.setreg("+", diagnostics[1].message)
        print "Copied diagnostic to clipboard"
      else
        print "No diagnostic found under cursor"
      end
    end

    map("<leader>dy", yank_diagnostic_under_cursor, "Diagnostic Yank")

    local client = vim.lsp.get_client_by_id(event.data.client_id)
    local bufnr = event.buf

    if client and client.server_capabilities.documentHighlightProvider then
      local highlight_augroup =
        vim.api.nvim_create_augroup("nvim-lsp-highlight", { clear = false })

      vim.api.nvim_create_autocmd({ "CursorHold", "CursorHoldI" }, {
        buffer = bufnr,
        group = highlight_augroup,
        callback = function()
          vim.lsp.buf.document_highlight()
        end,
      })

      vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
        buffer = bufnr,
        group = highlight_augroup,
        callback = function()
          vim.lsp.buf.clear_references()
        end,
      })

      vim.api.nvim_create_autocmd("LspDetach", {
        group = vim.api.nvim_create_augroup(
          "nvim-lsp-detach",
          { clear = true }
        ),
        callback = function(event2)
          vim.lsp.buf.clear_references()
          vim.api.nvim_clear_autocmds {
            group = "nvim-lsp-highlight",
            buffer = event2.buf,
          }
        end,
      })
    end

    if client then
      map("<leader>th", function()
        vim.lsp.inlay_hint.enable(
          not vim.lsp.inlay_hint.is_enabled { bufnr = event.buf }
        )
      end, "Toggle Inlay Hints")
    end
  end,
})

---@type table<number, {token:lsp.ProgressToken, msg:string, done:boolean}[]>
local progress = vim.defaulttable()
vim.api.nvim_create_autocmd("LspProgress", {
  ---@param ev {data: {client_id: integer, params: lsp.ProgressParams}}
  callback = function(ev)
    local client = vim.lsp.get_client_by_id(ev.data.client_id)
    local value = ev.data.params.value --[[@as {percentage?: number, title?: string, message?: string, kind: "begin" | "report" | "end"}]]
    if not client or type(value) ~= "table" then
      return
    end
    local p = progress[client.id]

    for i = 1, #p + 1 do
      if i == #p + 1 or p[i].token == ev.data.params.token then
        p[i] = {
          token = ev.data.params.token,
          msg = ("[%3d%%] %s%s"):format(
            value.kind == "end" and 100 or value.percentage or 100,
            value.title or "",
            value.message and (" **%s**"):format(value.message) or ""
          ),
          done = value.kind == "end",
        }
        break
      end
    end

    local msg = {} ---@type string[]
    progress[client.id] = vim.tbl_filter(function(v)
      return table.insert(msg, v.msg) or not v.done
    end, p)

    local spinner =
      { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" }
    vim.notify(table.concat(msg, "\n"), "info", {
      id = "lsp_progress",
      title = client.name,
      opts = function(notif)
        notif.icon = #progress[client.id] == 0 and " "
          or spinner[math.floor(vim.uv.hrtime() / (1e6 * 80)) % #spinner + 1]
      end,
    })
  end,
})

local capabilities = require("blink.cmp").get_lsp_capabilities()

require("mason").setup()

require("mason-tool-installer").setup {
  ensure_installed = {
    "lua_ls",
    "stylua",

    "clangd",
    "neocmakelsp",
    "cmakelang",
    "glsl_analyzer",

    "pyrefly",
    "debugpy",
    "ruff",
    "taplo",

    "ts_ls",
    "prettier",
    "biome",
    "oxfmt",
    "eslint_d",
    "oxlint",
    "tailwindcss",
    "emmet_language_server",
    "cssls",
    "astro",

    "gopls",
    "goimports",
    "golangci-lint",
    "delve",

    "rust_analyzer",

    "dockerls",

    "sqlfmt",
    "sqlfluff",

    "tex-fmt",
  },
}

require("mason-lspconfig").setup {
  ensure_installed = {},
  automatic_installation = false,
  handlers = {
    function(server_name)
      require("lspconfig")[server_name].setup { capabilities = capabilities }
    end,
  },
}

-- formatting
vim.pack.add { "https://github.com/stevearc/conform.nvim" }
require("conform").setup {
  formatters_by_ft = {
    javascript = { "biome", "oxfmt", "prettier", stop_after_first = true },
    typescript = { "biome", "oxfmt", "prettier", stop_after_first = true },
    javascriptreact = { "biome", "oxfmt", "prettier", stop_after_first = true },
    typescriptreact = { "biome", "oxfmt", "prettier", stop_after_first = true },
    css = { "prettier" },
    html = { "prettier" },
    astro = { "prettier" },
    json = { "jq" },
    yaml = { "prettier" },
    vimwiki = { "prettier" },
    lua = { "stylua" },
    c = { "clang_format" },
    cpp = { "clang_format" },
    cmake = { "cmake_format" },
    tex = { "tex-fmt" },
    go = { "gofmt", "goimports" },
    rust = { "rustfmt", lsp_format = "fallback" },
    python = { "ruff_fix", "ruff_format" },
    sql = { "sqlfmt" },
    toml = { "taplo" },
  },
  default_format_opts = {
    lsp_format = "fallback",
  },
  formatters = {
    biome = {
      require_cwd = true,
    },
    oxfmt = {
      require_cwd = true,
    },
  },
  format_on_save = {
    lsp_fallback = true,
    async = false,
    timeout_ms = 500,
  },
}

-- linting
vim.pack.add { "https://github.com/mfussenegger/nvim-lint" }
local lint = require "lint"

lint.linters_by_ft = {
  c = { "clangtidy" },
  cpp = { "clangtidy" },
  go = { "golangcilint" },
  rust = { "clippy" },
  python = { "ruff" },
  sql = { "sqlfluff" },
}

local js_fts = {
  javascript = true,
  javascriptreact = true,
  typescript = true,
  typescriptreact = true,
}

local js_markers = {
  { "biomejs", { "biome.json", "biome.jsonc" } },
  { "oxlint", { ".oxlintrc.json", "oxlint.json" } },
  {
    "eslint_d",
    {
      "eslint.config.js",
      "eslint.config.mjs",
      "eslint.config.cjs",
      "eslint.config.ts",
      "eslint.config.mts",
      "eslint.config.cts",
      ".eslintrc",
      ".eslintrc.js",
      ".eslintrc.cjs",
      ".eslintrc.json",
      ".eslintrc.yaml",
      ".eslintrc.yml",
    },
  },
}

local function resolve_linters(bufnr)
  local ft = vim.bo[bufnr].filetype
  if not js_fts[ft] then
    return lint.linters_by_ft[ft]
  end

  local name = vim.api.nvim_buf_get_name(bufnr)
  local start = name ~= "" and vim.fs.dirname(name) or vim.uv.cwd()
  for dir in vim.fs.parents(start .. "/x") do
    for _, m in ipairs(js_markers) do
      for _, file in ipairs(m[2]) do
        if vim.uv.fs_stat(dir .. "/" .. file) then
          return { m[1] }
        end
      end
    end
  end
  return {}
end

vim.api.nvim_create_autocmd({ "BufEnter", "BufWritePost", "InsertLeave" }, {
  group = vim.api.nvim_create_augroup("lint", { clear = true }),
  callback = function(args)
    local linters = resolve_linters(args.buf)
    if not linters or #linters == 0 then
      return
    end
    lint.try_lint(linters)
  end,
})

-- debugger
vim.pack.add {
  "https://github.com/mfussenegger/nvim-dap",
  {
    src = "https://github.com/igorlfs/nvim-dap-view",
    version = vim.version.range "1.*",
  },
  "https://codeberg.org/Jorenar/nvim-dap-disasm",
  "https://github.com/mfussenegger/nvim-dap-python",
  "https://github.com/leoluz/nvim-dap-go",
}

require("dap-go").setup {
  dap_configurations = {
    {
      type = "go",
      name = "Attach remote",
      mode = "remote",
      request = "attach",
    },
  },
  delve = {
    path = data_path .. "/nvim/mason/bin/dlv",
  },
}

local dap_python = require "dap-python"
dap_python.setup(data_path .. "/nvim/mason/packages/debugpy/venv/bin/python")
dap_python.test_runner = "pytest"

local dap = require "dap"

dap.adapters.gdb = {
  type = "executable",
  command = "gdb",
  args = { "--interpreter=dap", "--eval-command", "set print pretty on" },
}

dap.configurations.c = {
  {
    name = "Launch",
    type = "gdb",
    request = "launch",
    program = function()
      return vim.fn.input("Path to exe: ", vim.fn.getcwd() .. "/", "file")
    end,
    args = {}, -- provide arguments if needed
    cwd = "${workspaceFolder}",
    stopAtBeginningOfMainSubprogram = false,
  },
  {
    name = "Select and attach to process",
    type = "gdb",
    request = "attach",
    program = function()
      return vim.fn.input("Path to exe: ", vim.fn.getcwd() .. "/", "file")
    end,
    pid = function()
      local name = vim.fn.input "Executable name (filter): "
      return require("dap.utils").pick_process { filter = name }
    end,
    cwd = "${workspaceFolder}",
  },
  {
    name = "Attach to gdbserver :1234",
    type = "gdb",
    request = "attach",
    target = "localhost:1234",
    program = function()
      return vim.fn.input("Path to exe: ", vim.fn.getcwd() .. "/", "file")
    end,
    cwd = "${workspaceFolder}",
  },
}

dap.configurations.cpp = dap.configurations.c
dap.configurations.rust = dap.configurations.c

require("dap-view").setup {
  winbar = {
    sections = {
      "console",
      "watches",
      "scopes",
      "exceptions",
      "breakpoints",
      "threads",
      "repl",
      "disassembly",
    },
    controls = {
      enabled = true,
    },
  },
  windows = {
    size = 0.5,
    position = "right",
    terminal = {
      size = 0.5,
      position = "left",
      -- List of debug adapters for which the terminal should be ALWAYS hidden
      -- Can also be set to "true" to never show the terminal
      hide = {},
    },
  },
  hover = {
    border = "rounded",
  },
  -- TODO: Not working need to check
  virtual_text = {
    enabled = true,
  },
  auto_toggle = true,
}

require("dap-disasm").setup {
  dapview_register = true, -- Crucial: Tells the plugin to register with nvim-dap-view
  dapview = {
    keymap = "D", -- Shortcut to switch to this view in the winbar
    label = "Disassembly",
    short_label = "   [D]",
  },
  ins_before_memref = 16, -- Instructions to show before current PC
  ins_after_memref = 16, -- Instructions to show after current PC
}

km("n", "<leader>sb", [[:DapToggleBreakpoint<CR>]])
km("n", "<leader>dc", [[:DapContinue<CR>]])
km("n", "<leader>dn", [[:DapNew<CR>]])
km("n", "<leader>dd", [[:DapViewToggle<CR>]])
km("n", "<leader>dh", [[:DapViewHover<CR>]])

-- ai tools

vim.pack.add {
  "https://github.com/github/copilot.vim",
  "https://github.com/nickjvandyke/opencode.nvim",
}

km("i", "<C-J>", 'copilot#Accept("\\<CR>")', {
  expr = true,
  replace_keycodes = false,
})
vim.g.copilot_filetypes = { ["*"] = false }

local opencode_cmd = "opencode"
local snacks_terminal_opts = {
  win = {
    position = "right",
    enter = false,
  },
}
vim.g.opencode_opts = {
  server = {
    start = function()
      require("snacks.terminal").open(opencode_cmd, snacks_terminal_opts)
    end,
  },
}

-- Recommended/example keymaps
km({ "n", "x" }, "<C-a>", function()
  require("opencode").ask "@this: "
end, { desc = "Ask OpenCode…" })
km({ "n", "x" }, "<C-x>", function()
  require("opencode").select()
end, { desc = "Select OpenCode…" })
km({ "n", "x" }, "go", function()
  return require("opencode").operator "@this"
end, { desc = "Send range to OpenCode", expr = true })
km({ "n" }, "goo", function()
  return require("opencode").operator "@this" .. "_"
end, { desc = "Send line to OpenCode", expr = true })
km({ "n", "t" }, "<C-.>", function()
  require("snacks.terminal").toggle(opencode_cmd, snacks_terminal_opts)
end, { desc = "Toggle OpenCode" })

vim.api.nvim_create_autocmd("User", {
  pattern = { "OpencodeEvent:session.execution.started" },
  callback = function()
    local win = require("snacks.terminal").get(opencode_cmd, { create = false })
    if win then
      win:show()
    end
  end,
})

-- language specific tools
vim.pack.add {
  "https://github.com/nvim-flutter/flutter-tools.nvim",
}

require("flutter-tools").setup {
  lsp = {
    capabilities = capabilities,
  },
}
