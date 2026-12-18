-- Fugit2 Tab pane: NuiPopup-compatible pane backed by a normal window.
--
-- `layout = "tab"` uses this for the main status/graph panels. It keeps the
-- same small interface the views already rely on (bufnr, winid, border:set_text,
-- map/on/unmap) while the window itself is a regular split inside a dedicated
-- tabpage instead of a floating window.

local NuiPopup = require "nui.popup"

local TabPane = NuiPopup:extend "Fugit2TabPane"

local next_id = 0

---@param value unknown
---@return string
local function text_content(value)
  if type(value) == "string" then
    return value
  end
  if type(value) == "table" and type(value.content) == "function" then
    local ok, text = pcall(value.content, value)
    if ok and type(text) == "string" then
      return text
    end
  end
  return ""
end

---@param text string
---@return string
local function escape_statusline(text)
  return (text:gsub("%%", "%%%%"))
end

---@param options table
function TabPane:init(options)
  options = options or {}
  next_id = next_id + 1

  self.ns_id = options.ns_id
  if self.ns_id == nil then
    self.ns_id = vim.api.nvim_create_namespace("Fugit2TabPane" .. next_id)
  end

  self._ = {
    id = next_id,
    buf_options = options.buf_options or {},
    win_options = vim.tbl_extend("force", {
      number = false,
      relativenumber = false,
      signcolumn = "no",
      foldcolumn = "0",
    }, options.win_options or {}),
    loading = false,
    mounted = false,
    win_enter = options.enter and true or false,
    augroup = {
      hide = string.format("Fugit2TabPane%s_hide", next_id),
      unmount = string.format("Fugit2TabPane%s_unmount", next_id),
    },
  }

  local border = options.border or {}
  local border_text = border.text or {}
  self._title_top = text_content(border_text.top)
  self._title_bottom = text_content(border_text.bottom)

  self.border = {
    set_text = function(_, edge, text, _align)
      if edge == "top" then
        self._title_top = text_content(text)
      elseif edge == "bottom" then
        self._title_bottom = text_content(text)
      end
      self:_apply_window()
    end,
    set_highlight = function() end,
    set_style = function() end,
    _relayout = function() end,
  }

  self.bufnr = vim.api.nvim_create_buf(false, true)
  assert(self.bufnr, "Fugit2: failed to create tab pane buffer")

  local buf_options = vim.tbl_extend("force", { swapfile = false }, self._.buf_options)
  for key, value in pairs(buf_options) do
    pcall(vim.api.nvim_set_option_value, key, value, { buf = self.bufnr })
  end
end

function TabPane:_apply_window()
  if not self.winid or not vim.api.nvim_win_is_valid(self.winid) then
    return
  end

  for key, value in pairs(self._.win_options) do
    if key ~= "winbar" and key ~= "statusline" then
      pcall(vim.api.nvim_set_option_value, key, value, { win = self.winid })
    end
  end

  local top = self._title_top or ""
  local winbar = ""
  if top ~= "" then
    winbar = "%#Fugit2FloatTitle#" .. escape_statusline(top)
  end
  pcall(vim.api.nvim_set_option_value, "winbar", winbar, { win = self.winid })

  local bottom = self._title_bottom or ""
  local statusline = " "
  if bottom ~= "" then
    statusline = "%#FloatFooter#" .. escape_statusline(bottom)
  end
  pcall(vim.api.nvim_set_option_value, "statusline", statusline, { win = self.winid })
end

---@param winid integer
function TabPane:open(winid)
  if not self.bufnr or not vim.api.nvim_buf_is_valid(self.bufnr) then
    error("Fugit2: tab pane buffer is no longer valid")
  end

  self.winid = winid
  self._.mounted = true
  vim.api.nvim_win_set_buf(winid, self.bufnr)
  self:_apply_window()
end

function TabPane:mount()
  -- The layout manager owns window placement for tab panes. Keep this method
  -- for the common view interface; it opens a split only when called directly.
  if self.winid and vim.api.nvim_win_is_valid(self.winid) then
    return
  end
  vim.cmd("split")
  self:open(vim.api.nvim_get_current_win())
end

function TabPane:hide()
  if self.winid and vim.api.nvim_win_is_valid(self.winid) then
    pcall(vim.api.nvim_win_close, self.winid, true)
  end
  self.winid = nil
end

function TabPane:show()
  if not self.winid or not vim.api.nvim_win_is_valid(self.winid) then
    self:mount()
  end
end

function TabPane:unmount()
  if self.winid and vim.api.nvim_win_is_valid(self.winid) then
    pcall(vim.api.nvim_win_close, self.winid, true)
  end
  self.winid = nil

  if self.bufnr and vim.api.nvim_buf_is_valid(self.bufnr) then
    pcall(vim.api.nvim_buf_delete, self.bufnr, { force = true })
  end
  self.bufnr = nil
  self._.mounted = false
end

function TabPane:focus()
  if self.winid and vim.api.nvim_win_is_valid(self.winid) then
    vim.api.nvim_set_current_win(self.winid)
  end
end

---@param winid integer
---@return boolean
function TabPane:is_window(winid)
  return self.winid == winid
end

return TabPane
