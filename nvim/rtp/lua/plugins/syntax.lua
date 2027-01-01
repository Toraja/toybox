return {
	{
		-- This plugin has been archived but it is too much work to install those parsers manually, so this will be used for now.
		-- See https://www.qu8n.com/posts/treesitter-without-nvim-treesitter for migration to nvim-treesitter CLI.
		"nvim-treesitter/nvim-treesitter",
		lazy = false,
		build = ":TSUpdate",
		config = function()
			local langs = {
				"bash",
				"css",
				"csv",
				"diff",
				"fish",
				"git_config",
				"git_rebase",
				"gitattributes",
				"gitcommit",
				"gitignore",
				"go",
				"gotmpl", -- this is alias to helm but needed for gotmpl file
				"gomod",
				"gosum",
				"hcl",
				"helm",
				"html",
				"hurl",
				"ini",
				"javascript",
				"json",
				"just",
				"lua",
				"luadoc",
				"luap", -- lua patterns
				"make",
				"markdown",
				"markdown_inline",
				"powershell",
				"proto",
				"python",
				"query", -- treesitter query
				-- "regex", -- not sure how/when this works
				"rust",
				"sql",
				"ssh_config",
				"terraform", -- this is alias to hcl but this is needed for tf files
				"typescript",
				"toml",
				"vim",
				"vimdoc",
				"xml",
				"yaml",
			}
			---@diagnostic disable-next-line: missing-fields
			require("nvim-treesitter").install(langs)
			for _, lang in ipairs(langs) do
				vim.api.nvim_create_autocmd("FileType", {
					pattern = { lang },
					callback = function()
						-- highlighting
						vim.treesitter.start()
						-- folds
						vim.wo[0][0].foldexpr = "v:lua.vim.treesitter.foldexpr()"
						vim.wo[0][0].foldmethod = "expr"
						vim.wo[0][0].foldlevel = 99
						-- indentation
						vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
					end,
				})
			end
		end,
	},
	{
		"stevearc/conform.nvim",
		config = function()
			-- To customise formatters by projects, add below to .nvim.lua (e.g. for lua formatter):
			--[[
				require("conform").formatters.my_formatter = {
					command = "my_cmd",
					args = { "--super-flag" },
				}
				require("conform").formatters_by_ft.lua = { "my_formatter" }
			]]
			require("conform").setup({
				formatters_by_ft = {
					bash = { "shfmt" },
					fish = { "fish_indent" },
					go = { "goimports", "my_golines" },
					lua = { "stylua" },
					python = { "ruff_format" },
					rust = { "rustfmt" },
					sh = { "shfmt" },
					toml = { "taplo" },
					yaml = { "yamlfmt" },
				},
				default_format_opts = {
					lsp_format = "fallback",
				},
				formatters = {
					my_golines = {
						command = "golines",
						args = {
							"--tab-len=1", -- lll linter treats tab as single char
							"--max-len=120",
							"--base-formatter=gofmt",
							"--no-reformat-tags",
						},
					},
				},
			})

			local ft_common = require("ft-common")
			ft_common.set_ft_keymap({
				f = { rhs = require("conform").format, opts = { desc = "Format", silent = true } },
			})

			vim.api.nvim_create_autocmd("BufWritePre", {
				group = vim.api.nvim_create_augroup("AutoFormat", {}),
				pattern = "*",
				callback = function(args)
					if ft_common.is_auto_format_disabled() then
						return
					end

					require("conform").format({ bufnr = args.buf })
				end,
			})
		end,
		event = "VeryLazy",
	},
	{
		"mhartington/formatter.nvim",
		enabled = false,
		config = function()
			require("formatter").setup({
				logging = true,
				log_level = vim.log.levels.WARN,
				filetype = {
					fish = {
						require("formatter.filetypes.fish").fishindent,
					},
					-- golines does not recognise `nolint:lll` comment and that is troubling
					-- go = {
					-- 	function()
					-- 		local fmt = require("formatter.filetypes.go").golines()
					-- 		fmt.args = {
					-- 			"--max-len",
					-- 			"120",
					-- 			"--tab-len",
					-- 			"1", -- align with golangci-lint (lll)
					-- 			"--base-formatter",
					-- 			"gofumpt", -- goimports is super slow
					-- 		}
					-- 		return fmt
					-- 	end,
					-- },
					json = {
						vim.lsp.buf.format,
					},
					jsonc = {
						vim.lsp.buf.format,
					},
					lua = {
						require("formatter.filetypes.lua").stylua,
					},
					python = {
						require("formatter.filetypes.python").ruff,
					},
					rust = {
						require("formatter.filetypes.rust").rustfmt,
					},
					sh = {
						function()
							local fmt = require("formatter.filetypes.sh").shfmt()
							vim.list_extend(fmt.args, { "--space-redirects" })
							return fmt
						end,
					},
					toml = {
						require("formatter.filetypes.toml").taplo,
					},
					yaml = {
						require("formatter.filetypes.yaml").yamlfmt,
					},
				},
			})

			local ft_common = require("ft-common")
			ft_common.set_ft_keymap({
				f = { rhs = "Format", opts = { desc = "Format", silent = true } },
			})

			vim.api.nvim_create_autocmd("BufWritePost", {
				group = vim.api.nvim_create_augroup("AutoFormat", {}),
				pattern = "*",
				callback = function()
					if ft_common.is_auto_format_disabled() then
						return
					end

					vim.cmd("FormatWrite")
				end,
			})
		end,
		event = "VeryLazy",
	},
	{
		"mfussenegger/nvim-lint",
		config = function()
			local lint = require("lint")
			lint.linters_by_ft = {
				go = { "golangcilint" },
				json = { "jq" },
				python = { "ruff" },
				rust = { "clippy" },
				yaml = { "yamllint" },
			}

			local severities = {
				error = "E",
				warning = "W",
				refactor = "I",
				convention = "H",
			}

			---@return string?
			local function get_golangci_lint_root()
				return vim.fs.root(0, { ".golangci.yml", ".golangci.yaml", ".golangci.toml" })
			end
			---@param extra string?
			local function notify_no_issue(extra)
				local msg = "No issue found"
				if extra ~= nil then
					msg = msg .. string.format(" (%s)", extra)
				end
				vim.notify(msg, vim.log.levels.Info, { title = "nvim-lint: golangcilint_ws" })
			end
			local custom_linters = { go = { "golangcilint_ws" } }
			local golangcilint_ws = vim.deepcopy(require("lint.linters.golangcilint"))
			golangcilint_ws.args = {
				"run",
				"--output.json.path=stdout",
				"--max-issues-per-linter=100",
				"--max-same-issues=100",
				"--issues-exit-code=0",
				"--show-stats=false",
				function()
					return vim.fs.joinpath(get_golangci_lint_root(), "...")
				end,
			}
			golangcilint_ws.parser = function(output, _, cwd)
				vim.cmd("echo ''") -- clear command line

				if output == "" then
					notify_no_issue("empty output")
					return {}
				end
				local decoded = vim.json.decode(output)
				if decoded["Issues"] == nil or type(decoded["Issues"]) == "userdata" then
					notify_no_issue("nil issues")
					return {}
				end

				-- Here found issues are directly set to quickfix instead of returning vim.Diagnostic[]
				-- as vim.Diagnostic only has `bufnr` field and no field for filename, which means vim.Diagnostic
				-- expects the target buffers to be already opened.
				local qfs = {}
				for _, item in ipairs(decoded["Issues"]) do
					local linted_file = vim.fs.joinpath(get_golangci_lint_root(), item.Pos.Filename)
					table.insert(qfs, {
						filename = linted_file,
						lnum = item.Pos.Line > 0 and item.Pos.Line or 0,
						col = item.Pos.Column > 0 and item.Pos.Column or 0,
						end_lnum = item.Pos.Line > 0 and item.Pos.Line or 0,
						end_col = item.Pos.Column > 0 and item.Pos.Column or 0,
						type = severities[item.Severity] or severities.warning,
						text = item.Text,
					})
				end
				vim.fn.setqflist(qfs)
				if vim.tbl_count(qfs) == 0 then
					notify_no_issue()
					return {}
				end

				vim.cmd("copen")
				return {}
			end
			lint.linters.golangcilint_ws = golangcilint_ws

			local ft_common = require("ft-common")
			ft_common.set_ft_keymap({
				l = { rhs = "lua require('lint').try_lint()", opts = { desc = "Lint", silent = true } },
			})

			vim.api.nvim_create_user_command("LintCustom", function(cmds)
				lint.try_lint({ cmds.fargs[1] })
			end, {
				nargs = 1,
				complete = function(_, _, _)
					return custom_linters[vim.api.nvim_get_option_value("filetype", { scope = "local" })]
				end,
			})

			vim.api.nvim_create_autocmd("BufWritePost", {
				group = vim.api.nvim_create_augroup("AutoLint", {}),
				pattern = "*",
				callback = function()
					lint.try_lint()
				end,
			})
		end,
		event = "VeryLazy",
		cmd = { "LintCustom" },
	},
}
