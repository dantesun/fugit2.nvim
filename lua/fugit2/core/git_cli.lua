-- Git command-line helper for operations not exposed through libgit2
-- (worktrees and branch rename/delete). All commands use argv lists, never
-- shell strings, so branch names and paths do not need escaping.

local M = {}

local function trim(str)
  return (str or ""):gsub("^%s+", ""):gsub("%s+$", "")
end

local function normalize_dir(dir)
  local path = vim.fs.normalize(vim.fn.fnamemodify(dir, ":p"))
  if #path > 1 then
    path = path:gsub("/+$", "")
  end
  return path
end

---Run git in a directory.
---@param cwd string
---@param args string[]
---@return string? stdout
---@return string? err
---@return integer code
function M.run(cwd, args)
  local cmd = { "git" }
  vim.list_extend(cmd, args)

  local ok, res = pcall(function()
    return vim.system(cmd, { cwd = cwd, text = true }):wait()
  end)

  if not ok then
    return nil, tostring(res), -1
  end

  if res.code ~= 0 then
    local err = trim(res.stderr)
    if err == "" then
      err = trim(res.stdout)
    end
    if err == "" then
      err = "git exited with code " .. tostring(res.code)
    end
    return nil, err, res.code
  end

  return res.stdout or "", nil, 0
end

---Resolve a worktree path relative to the repository root, expanding ~.
---@param repo_dir string
---@param input string
---@return string? path
---@return string? err
function M.resolve_path(repo_dir, input)
  input = trim(input)
  if input == "" then
    return nil, "Worktree path is empty"
  end

  if vim.startswith(input, "~") then
    input = vim.fn.expand(input)
  end

  local path = input
  if not vim.startswith(path, "/") and not path:match "^%a:[/\\]" then
    path = normalize_dir(repo_dir) .. "/" .. path
  end

  path = vim.fs.normalize(path)
  if #path > 1 then
    path = path:gsub("/+$", "")
  end
  return path
end

---Validate a local branch name.
---@param branch string
---@return boolean valid
---@return string? err
function M.validate_branch(branch)
  branch = trim(branch)
  if branch == "" then
    return false, "Branch name is empty"
  end
  if vim.startswith(branch, "-") then
    return false, "Invalid branch name: " .. branch
  end

  local out, err = M.run(".", { "check-ref-format", "--branch", branch })
  if not out then
    return false, "Invalid branch name '" .. branch .. "': " .. (err or "unknown error")
  end
  if trim(out) ~= branch then
    return false, "Invalid branch name: " .. branch
  end
  return true, nil
end

---Return true when the local branch ref exists.
---@param repo_dir string
---@param branch string
---@return boolean? exists
---@return string? err
function M.branch_exists_local(repo_dir, branch)
  local out, err, code = M.run(repo_dir, { "show-ref", "--verify", "--quiet", "refs/heads/" .. branch })
  if out then
    return true, nil
  end
  if code == 1 then
    return false, nil
  end
  return nil, err
end

---Return the current local branch name, or nil for detached HEAD.
---@param repo_dir string
---@return string? branch
---@return string? err
function M.current_branch(repo_dir)
  local out, err, code = M.run(repo_dir, { "symbolic-ref", "--quiet", "--short", "HEAD" })
  if out then
    local branch = trim(out)
    return branch ~= "" and branch or nil, nil
  end
  if code == 1 then
    return nil, nil
  end
  return nil, err
end

---Parse `git worktree list --porcelain` output.
---@param output string
---@return table[]
local function parse_worktrees(output)
  local entries = {}
  local current = nil

  local function push_current()
    if current then
      current.is_main = #entries == 0
      current.branch_name = current.branch and current.branch:gsub("^refs/heads/", "") or nil
      entries[#entries + 1] = current
      current = nil
    end
  end

  for line in vim.gsplit(output or "", "\n", { plain = true }) do
    if line == "" then
      push_current()
    else
      local key, value = line:match "^(%S+)%s*(.*)$"
      if key == "worktree" then
        push_current()
        current = {
          path = vim.fs.normalize(value),
          head = "",
          bare = false,
          detached = false,
          locked = false,
          prunable = false,
        }
      elseif current then
        if key == "HEAD" then
          current.head = value
        elseif key == "branch" then
          current.branch = value
        elseif key == "bare" then
          current.bare = true
        elseif key == "detached" then
          current.detached = true
        elseif key == "locked" then
          current.locked = true
          current.lock_reason = value ~= "" and value or nil
        elseif key == "prunable" then
          current.prunable = true
          current.prunable_reason = value ~= "" and value or nil
        end
      end
    end
  end
  push_current()

  return entries
end

---Return true when a worktree has uncommitted changes.
---@param path string
---@return boolean? dirty
---@return string? err
function M.is_dirty(path)
  if not path or vim.uv.fs_stat(path) == nil then
    return nil, "Worktree path does not exist: " .. tostring(path)
  end
  local out, err = M.run(path, { "status", "--porcelain" })
  if not out then
    return nil, err
  end
  return trim(out) ~= "", nil
end

---List worktrees with HEAD/branch/dirty status.
---@param repo_dir string
---@return table[]? entries
---@return string? err
function M.list_worktrees(repo_dir)
  local out, err = M.run(repo_dir, { "worktree", "list", "--porcelain" })
  if not out then
    return nil, err
  end

  local entries = parse_worktrees(out)
  for _, entry in ipairs(entries) do
    if entry.bare then
      entry.status = "bare"
    elseif entry.prunable or vim.uv.fs_stat(entry.path) == nil then
      entry.status = "missing"
    else
      local dirty, dirty_err = M.is_dirty(entry.path)
      if dirty == nil then
        entry.status = "missing"
        entry.status_err = dirty_err
      else
        entry.status = dirty and "dirty" or "clean"
      end
    end
  end

  return entries, nil
end

---Add a worktree. Existing local branches are checked out directly; otherwise
---a new branch is created from the current HEAD.
---@param repo_dir string
---@param input_path string
---@param input_branch string
---@return table? result { path, branch, created_branch }
---@return string? err
function M.add_worktree(repo_dir, input_path, input_branch)
  local path, path_err = M.resolve_path(repo_dir, input_path)
  if not path then
    return nil, path_err
  end

  if vim.uv.fs_stat(path) ~= nil then
    return nil, "Target path already exists: " .. path
  end

  local branch = trim(input_branch)
  local valid, branch_err = M.validate_branch(branch)
  if not valid then
    return nil, branch_err
  end

  local exists, exists_err = M.branch_exists_local(repo_dir, branch)
  if exists == nil then
    return nil, exists_err
  end

  local entries, list_err = M.list_worktrees(repo_dir)
  if not entries then
    return nil, list_err
  end
  for _, entry in ipairs(entries) do
    if entry.branch_name == branch then
      return nil, "Branch '" .. branch .. "' is already checked out in worktree: " .. entry.path
    end
  end

  local args
  if exists then
    args = { "worktree", "add", path, branch }
  else
    args = { "worktree", "add", "-b", branch, path, "HEAD" }
  end

  local out, cmd_err = M.run(repo_dir, args)
  if not out then
    return nil, cmd_err
  end

  return {
    path = path,
    branch = branch,
    created_branch = not exists,
  }, nil
end

---Remove a worktree via git so its directory and metadata are both cleaned up.
---@param repo_dir string
---@param path string
---@param force boolean?
---@return boolean? ok
---@return string? err
function M.remove_worktree(repo_dir, path, force)
  local args = { "worktree", "remove" }
  if force then
    args[#args + 1] = "--force"
  end
  args[#args + 1] = path

  local out, err = M.run(repo_dir, args)
  if not out then
    return nil, err
  end
  return true, nil
end

---Rename a local branch.
---@param repo_dir string
---@param old_name string
---@param new_name string
---@return boolean? ok
---@return string? err
function M.rename_branch(repo_dir, old_name, new_name)
  old_name = trim(old_name)
  new_name = trim(new_name)
  if old_name == "" or new_name == "" then
    return nil, "Branch name is empty"
  end
  if old_name == new_name then
    return nil, "New branch name is the same as old name"
  end
  local valid, branch_err = M.validate_branch(new_name)
  if not valid then
    return nil, branch_err
  end

  local out, err = M.run(repo_dir, { "branch", "-m", old_name, new_name })
  if not out then
    return nil, err
  end
  return true, nil
end

---Delete a local branch.
---@param repo_dir string
---@param branch string
---@param force boolean?
---@return boolean? ok
---@return string? err
function M.delete_branch(repo_dir, branch, force)
  branch = trim(branch)
  if branch == "" then
    return nil, "Branch name is empty"
  end
  local out, err = M.run(repo_dir, { "branch", force and "-D" or "-d", branch })
  if not out then
    return nil, err
  end
  return true, nil
end

---Check whether branch is an ancestor of into (default HEAD).
---@param repo_dir string
---@param branch string
---@param into string?
---@return boolean? merged
---@return string? err
function M.is_branch_merged(repo_dir, branch, into)
  local out, err, code = M.run(repo_dir, { "merge-base", "--is-ancestor", branch, into or "HEAD" })
  if out then
    return true, nil
  end
  if code == 1 then
    return false, nil
  end
  return nil, err
end

return M
