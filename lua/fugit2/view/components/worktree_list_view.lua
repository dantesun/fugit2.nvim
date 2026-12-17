---Fugit2 Worktree list sub view

local NuiLine = require "nui.line"
local NuiPopup = require "nui.popup"
local NuiText = require "nui.text"
local Object = require "nui.object"

---@class Fugit2WorktreeListView
---@field ns_id integer
---@field popup NuiPopup
---@field closed boolean
local WorktreeListView = Object "Fugit2WorktreeListView"

local MODE_FOOTERS = {
  list = " o/<CR>:open  d:delete  q:quit ",
  open = " o/<CR>:open  q:quit ",
  delete = " d/<CR>:delete  q:quit ",
}

---@param ns_id integer
---@param entries table[]
---@param opts { title: string?, footer: string?, mode: string? }?
function WorktreeListView:init(ns_id, entries, opts)
  opts = opts or {}
  self.ns_id = ns_id
  self.closed = false

  ---@type table[]
  self._entries = entries
  ---@type NuiLine[]
  self._lines = {}
  ---@type fun(action: string, entry: table)?
  self._action_fn = nil
  self._mode = opts.mode or "list"
  self._footer = opts.footer or MODE_FOOTERS[self._mode] or MODE_FOOTERS.list

  self.popup = NuiPopup {
    ns_id = ns_id,
    enter = true,
    focusable = true,
    relative = "editor",
    position = "50%",
    size = { width = 100, height = math.max(#entries, 1) },
    border = {
      style = "rounded",
      padding = { top = 0, bottom = 0, left = 1, right = 1 },
      text = {
        top = NuiText(opts.title or " Worktrees ", "Fugit2FloatTitle"),
        top_align = "left",
        bottom = NuiText(self._footer, "FloatFooter"),
        bottom_align = "right",
      },
    },
    win_options = {
      winhighlight = "Normal:Normal,FloatBorder:FloatBorder",
      cursorline = true,
      wrap = false,
    },
    buf_options = {
      modifiable = false,
      readonly = true,
      buftype = "nofile",
      swapfile = false,
      filetype = "fugit2-worktree",
    },
  }

  self:_build_lines()
end

---@param entry table
---@return string
local function worktree_branch_text(entry)
  if entry.bare then
    return "(bare)"
  elseif entry.branch_name and entry.branch_name ~= "" then
    return entry.branch_name
  elseif entry.detached then
    local head = entry.head or ""
    return "detached@" .. head:sub(1, 7)
  end
  return "(unknown)"
end

---Builds NuiLine list from worktree entries.
function WorktreeListView:_build_lines()
  self._lines = {}
  for _, entry in ipairs(self._entries) do
    local line = NuiLine()
    line:append(entry.path, entry.is_main and "Fugit2BranchHead" or nil)
    line:append "  "
    line:append(worktree_branch_text(entry), "Fugit2ObjectId")
    line:append "  "
    line:append(entry.status or "unknown", entry.status == "dirty" and "Fugit2Untracked" or "Fugit2Staged")
    if entry.is_main then
      line:append "  [main]"
    end
    self._lines[#self._lines + 1] = line
  end
end

---Returns worktree entry at cursor position.
---@param linenr integer?
---@return table? entry
function WorktreeListView:get_entry(linenr)
  if not linenr then
    local winid = self.popup.winid
    if not winid or not vim.api.nvim_win_is_valid(winid) then
      return nil
    end
    linenr = vim.api.nvim_win_get_cursor(winid)[1]
  end
  return self._entries[linenr]
end

---Renders lines into buffer.
function WorktreeListView:render()
  local bufnr = self.popup.bufnr
  local ns_id = self.ns_id

  vim.api.nvim_buf_set_option(bufnr, "modifiable", true)
  vim.api.nvim_buf_set_option(bufnr, "readonly", false)

  local lines = vim.tbl_map(function(l)
    return l:content()
  end, self._lines)
  vim.api.nvim_buf_set_lines(bufnr, 0, -1, true, lines)

  for i, l in ipairs(self._lines) do
    l:highlight(bufnr, ns_id, i)
  end

  vim.api.nvim_buf_set_option(bufnr, "readonly", true)
  vim.api.nvim_buf_set_option(bufnr, "modifiable", false)
end

---Replaces entries and re-renders.
---@param entries table[]
function WorktreeListView:update(entries)
  self._entries = entries
  self:_build_lines()
  self.popup:update_layout { size = { width = 100, height = math.max(#entries, 1) } }
  self:render()
end

---Registers action callback.
---@param fn fun(action: string, entry: table)
function WorktreeListView:on_action(fn)
  self._action_fn = fn
end

---Closes and unmounts the popup.
function WorktreeListView:close()
  if self.closed then
    return
  end
  self.closed = true
  self.popup:unmount()
end

---Mounts popup and sets up keymaps.
function WorktreeListView:mount()
  self.popup:mount()
  self:render()

  local opts = { noremap = true, nowait = true }

  self.popup:map("n", { "q", "<esc>" }, function()
    self:close()
  end, opts)

  local function trigger(action)
    local entry = self:get_entry()
    if entry and self._action_fn then
      self._action_fn(action, entry)
    end
  end

  if self._mode == "open" then
    self.popup:map("n", { "o", "<cr>" }, function()
      trigger "open"
    end, opts)
  elseif self._mode == "delete" then
    self.popup:map("n", { "d", "<cr>" }, function()
      trigger "delete"
    end, opts)
  else
    self.popup:map("n", { "o", "<cr>" }, function()
      trigger "open"
    end, opts)
    self.popup:map("n", "d", function()
      trigger "delete"
    end, opts)
  end
end

return WorktreeListView
