---Health checks for Fugit2

local M = {}

function M.check()
  vim.health.start "fugit2"

  local config = require "fugit2.config"
  local libgit2 = require "fugit2.core.libgit2"
  local cfg = config.config or {}

  -- libgit2
  local detected, detect_err = libgit2.health_check(cfg.libgit2_path)
  if detected then
    vim.health.ok(
      string.format(
        "libgit2 %s found at %s (required >= %s)",
        libgit2.version_string(detected.version),
        detected.path,
        libgit2.version_string(libgit2.MIN_VERSION)
      )
    )
  else
    vim.health.error(
      "No usable libgit2 found: " .. (detect_err or "unknown error"),
      { libgit2.installation_hint(), "Set libgit2_path if libgit2 is installed in a non-standard location." }
    )
  end

  -- git CLI (used for worktree and branch rename/delete operations)
  local ok, res = pcall(function()
    return vim.system({ "git", "--version" }, { text = true }):wait()
  end)
  if ok and res and res.code == 0 then
    local version = vim.trim(res.stdout or "")
    if version ~= "" then
      vim.health.ok("git CLI: " .. version)
    else
      vim.health.ok "git CLI is available"
    end
  else
    local err = ok and res and vim.trim((res.stderr or "")) or tostring(res)
    vim.health.error("git CLI is not available: " .. (err ~= "" and err or "command not found"), {
      "Install git and make sure it is on PATH. Worktree management and branch rename/delete require it.",
    })
  end

  -- external codediff integration
  if cfg.external_codediff then
    if vim.fn.exists ":CodeDiff" > 0 then
      vim.health.ok "external_codediff is enabled and :CodeDiff is available"
    else
      vim.health.warn("external_codediff is enabled but :CodeDiff is not defined (codediff.nvim is not loaded)", {
        "Fugit2 will fall back to its built-in diff view.",
      })
    end
  else
    vim.health.info "external_codediff is disabled (using Fugit2's built-in diff view)"
  end

  vim.health.info("Layout: " .. tostring(cfg.layout or "float"))
  local worktree_key = cfg.file_tree_maps and cfg.file_tree_maps.menu and cfg.file_tree_maps.menu.worktree
  vim.health.info("Worktree menu key: " .. tostring(worktree_key or "(disabled)"))
end

return M
