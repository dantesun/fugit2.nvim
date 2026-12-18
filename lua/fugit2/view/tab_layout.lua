-- Fugit2 Tab layout: a drop-in layout manager for main status/graph panes.
--
-- Unlike NuiLayout's floating mode, it creates a dedicated tabpage and ordinary
-- split windows. Panes are still the same view objects (TabPane exposes the
-- NuiPopup fields the views use), so layout updates (main <-> patch view,
-- status input/command bar, graph branch/log) keep working.

local NuiLayout = require "nui.layout"

local TabPane = require "fugit2.view.tab_pane"

local TabLayout = {}
TabLayout.__index = TabLayout

---@param value unknown
---@return boolean
local function is_box(value)
  return type(value) == "table" and (value.component ~= nil or value.box ~= nil)
end

---@param value unknown
---@return boolean
local function is_box_array(value)
  return type(value) == "table" and value[1] ~= nil and is_box(value[1])
end

---@param box table
---@param out table
local function collect_panes(box, out)
  if not box then
    return
  end
  if box.component then
    out[#out + 1] = box.component
  elseif box.box then
    for _, child in ipairs(box.box) do
      collect_panes(child, out)
    end
  end
end

---@param child table
---@param dir string
---@return integer?
local function fixed_size(child, dir)
  local size = child.size
  local key = dir == "row" and "width" or "height"
  if type(size) == "number" then
    return size
  end
  if type(size) == "table" then
    local value = size[key]
    if type(value) == "number" then
      return value
    end
  end
  return nil
end

---@param children table[]
---@param dir string
---@param total integer
---@return integer[]
local function allocate(children, dir, total)
  local weights = {}
  local fixed = 0
  local grow_total = 0

  for i, child in ipairs(children) do
    local grow = child.grow
    if type(grow) == "number" and grow > 0 then
      weights[i] = grow
      grow_total = grow_total + grow
    else
      local size = math.max(1, fixed_size(child, dir) or 1)
      weights[i] = -size
      fixed = fixed + size
    end
  end

  local separators = math.max(0, #children - 1)
  local available = math.max(#children, total - separators)
  local sizes = {}

  if grow_total > 0 then
    local remaining = math.max(grow_total, available - fixed)
    local last_grow
    for i, weight in ipairs(weights) do
      if weight > 0 then
        last_grow = i
      end
    end
    local used = 0
    for i, weight in ipairs(weights) do
      if weight > 0 then
        if i == last_grow then
          sizes[i] = math.max(1, remaining - used)
        else
          sizes[i] = math.max(1, math.floor(remaining * weight / grow_total))
          used = used + sizes[i]
        end
      else
        sizes[i] = -weight
      end
    end
  else
    local sum = 0
    for i, weight in ipairs(weights) do
      sizes[i] = -weight
      sum = sum + sizes[i]
    end
    if sum > 0 then
      local scale = available / sum
      for i = 1, #sizes do
        sizes[i] = math.max(1, math.floor(sizes[i] * scale))
      end
    end
  end

  return sizes
end

---@param options table?
---@param box table?
function TabLayout.new(options, box)
  if box == nil then
    box = options
    options = {}
  end
  if is_box_array(box) then
    box = NuiLayout.Box(box)
  elseif is_box(box) then
    box = box
  else
    box = NuiLayout.Box(box)
  end

  local self = setmetatable({}, TabLayout)
  self.options = options or {}
  self._ = {
    box = box,
    mounted = false,
    building = false,
    tabpage = nil,
    orig_tab = nil,
    orig_win = nil,
  }
  self._panes = {}
  self._saved = {}
  return self
end

---@param pane table
function TabLayout:_remember_pane(pane)
  for _, existing in ipairs(self._panes) do
    if existing == pane then
      return
    end
  end
  self._panes[#self._panes + 1] = pane
end

---@param pane table
---@param winid integer
function TabLayout:_open_pane(pane, winid)
  self:_remember_pane(pane)

  if pane:is_instance_of(TabPane) then
    pane:open(winid)
  elseif pane.open then
    pane:open(winid)
  else
    -- Should not happen for layout=tab; keep the error visible instead of
    -- silently mounting a floating popup inside a normal tab layout.
    error("Fugit2: layout=tab encountered a non-tab pane")
  end

  local saved = self._saved[pane]
  if saved and saved.cursor and saved.bufnr == pane.bufnr and pane.bufnr and vim.api.nvim_buf_is_valid(pane.bufnr) then
    local line_count = math.max(1, vim.api.nvim_buf_line_count(pane.bufnr))
    local row = math.min(math.max(saved.cursor[1] or 1, 1), line_count)
    local line = vim.api.nvim_buf_get_lines(pane.bufnr, row - 1, row, false)[1] or ""
    local col = math.min(saved.cursor[2] or 0, math.max(0, #line))
    pcall(vim.api.nvim_win_set_cursor, winid, { row, col })
    if saved.topline and saved.topline > 1 then
      pcall(vim.api.nvim_win_call, winid, function()
        vim.cmd("normal! " .. saved.topline .. "zt")
      end)
    end
  end
end

---@param box table
---@param winid integer
function TabLayout:_build(box, winid)
  if not winid or not vim.api.nvim_win_is_valid(winid) then
    return
  end

  if box.component then
    self:_open_pane(box.component, winid)
    return
  end

  local children = box.box
  if not children or #children == 0 then
    return
  end
  if #children == 1 then
    self:_build(children[1], winid)
    return
  end

  local dir = box.dir or "col"
  local total = dir == "row" and vim.api.nvim_win_get_width(winid) or vim.api.nvim_win_get_height(winid)
  local sizes = allocate(children, dir, total)
  local wins = { winid }

  for i = 2, #children do
    local previous = wins[i - 1]
    local new_winid = vim.api.nvim_win_call(previous, function()
      vim.cmd(dir == "row" and "vsplit" or "split")
      return vim.api.nvim_get_current_win()
    end)
    wins[i] = new_winid
  end

  for i = 1, #wins - 1 do
    local size = math.max(1, sizes[i] or 1)
    if dir == "row" then
      pcall(vim.api.nvim_win_set_width, wins[i], size)
    else
      pcall(vim.api.nvim_win_set_height, wins[i], size)
    end
  end

  for i, child in ipairs(children) do
    self:_build(child, wins[i])
  end
end

---@return integer
function TabLayout:_survivor(tabpage)
  local wins = vim.api.nvim_tabpage_list_wins(tabpage)
  local current = vim.api.nvim_get_current_win()
  for _, winid in ipairs(wins) do
    if winid == current and vim.api.nvim_win_is_valid(winid) then
      return winid
    end
  end
  for _, winid in ipairs(wins) do
    if vim.api.nvim_win_is_valid(winid) then
      return winid
    end
  end
  return nil
end

function TabLayout:_save_cursors()
  self._saved = {}
  for _, pane in ipairs(self._panes) do
    if pane.winid and vim.api.nvim_win_is_valid(pane.winid) and pane.bufnr then
      local ok, cursor = pcall(vim.api.nvim_win_get_cursor, pane.winid)
      local topline = 1
      local ok_info, info = pcall(vim.fn.getwininfo, pane.winid)
      if ok_info and type(info) == "table" and info[1] then
        topline = info[1].topline or 1
      end
      if ok then
        self._saved[pane] = {
          bufnr = pane.bufnr,
          cursor = cursor,
          topline = topline,
        }
      end
    end
  end
end

function TabLayout:_rebuild()
  local tabpage = self._.tabpage
  if not tabpage or not vim.api.nvim_tabpage_is_valid(tabpage) then
    return
  end

  self:_save_cursors()
  self._.building = true

  local survivor = self:_survivor(tabpage)
  if not survivor then
    pcall(vim.api.nvim_set_current_tabpage, tabpage)
    vim.cmd("new")
    survivor = vim.api.nvim_get_current_win()
  end

  for _, winid in ipairs(vim.api.nvim_tabpage_list_wins(tabpage)) do
    if winid ~= survivor and vim.api.nvim_win_is_valid(winid) then
      pcall(vim.api.nvim_win_close, winid, true)
    end
  end

  if not vim.api.nvim_win_is_valid(survivor) then
    self._.building = false
    return
  end

  vim.api.nvim_set_current_win(survivor)
  pcall(vim.api.nvim_set_option_value, "winfixwidth", false, { win = survivor })
  pcall(vim.api.nvim_set_option_value, "winfixheight", false, { win = survivor })

  self:_build(self._.box, survivor)
  self._.building = false
end

function TabLayout:mount()
  if self._.mounted then
    return
  end

  self._.orig_win = vim.api.nvim_get_current_win()
  self._.orig_tab = vim.api.nvim_get_current_tabpage()

  vim.cmd("tabnew")
  self._.tabpage = vim.api.nvim_get_current_tabpage()
  local temp_buf = vim.api.nvim_get_current_buf()
  self._.mounted = true
  self._.building = true

  local root = vim.api.nvim_get_current_win()
  pcall(vim.api.nvim_set_option_value, "winfixwidth", false, { win = root })
  pcall(vim.api.nvim_set_option_value, "winfixheight", false, { win = root })
  self:_build(self._.box, root)

  self._.building = false

  if
    temp_buf
    and vim.api.nvim_buf_is_valid(temp_buf)
    and vim.api.nvim_buf_get_name(temp_buf) == ""
    and not vim.bo[temp_buf].modified
  then
    local in_use = false
    for _, pane in ipairs(self._panes) do
      if pane.bufnr == temp_buf then
        in_use = true
        break
      end
    end
    if not in_use then
      pcall(vim.api.nvim_buf_delete, temp_buf, { force = true })
    end
  end
end

function TabLayout:unmount()
  if not self._.mounted then
    return
  end
  self._.building = true

  local tabpage = self._.tabpage
  local orig_win = self._.orig_win
  local orig_tab = self._.orig_tab

  if orig_win and vim.api.nvim_win_is_valid(orig_win) then
    pcall(vim.api.nvim_set_current_win, orig_win)
  elseif orig_tab and vim.api.nvim_tabpage_is_valid(orig_tab) then
    pcall(vim.api.nvim_set_current_tabpage, orig_tab)
  end

  if tabpage and vim.api.nvim_tabpage_is_valid(tabpage) then
    for _, winid in ipairs(vim.api.nvim_tabpage_list_wins(tabpage)) do
      if vim.api.nvim_win_is_valid(winid) then
        pcall(vim.api.nvim_win_close, winid, true)
      end
    end
  end

  for _, pane in ipairs(self._panes) do
    pcall(pane.unmount, pane)
  end
  self._panes = {}
  self._saved = {}
  self._.mounted = false
  self._.tabpage = nil
  self._.building = false

  if orig_win and vim.api.nvim_win_is_valid(orig_win) then
    pcall(vim.api.nvim_set_current_win, orig_win)
  end
end

function TabLayout:hide()
  local tabpage = self._.tabpage
  if tabpage and vim.api.nvim_tabpage_is_valid(tabpage) then
    for _, winid in ipairs(vim.api.nvim_tabpage_list_wins(tabpage)) do
      local buf = vim.api.nvim_win_get_buf(winid)
      local ok, pane = pcall(function()
        for _, candidate in ipairs(self._panes) do
          if candidate.bufnr == buf then
            return candidate
          end
        end
      end)
      if ok and pane and pane.hide then
        pane:hide()
      else
        pcall(vim.api.nvim_win_close, winid, true)
      end
    end
  end
end

function TabLayout:show()
  if not self._.mounted then
    return self:mount()
  end
  self:_rebuild()
end

---@param config table
---@param box table?
function TabLayout:update(config, box)
  if box == nil and (is_box(config) or is_box_array(config)) then
    box = config
    config = {}
  end

  if box then
    if is_box(box) then
      self._.box = box
    else
      self._.box = NuiLayout.Box(box)
    end
  end

  if self._.mounted then
    self:_rebuild()
  end
end

---@return boolean
function TabLayout:is_building()
  return self._.building
end

return {
  new = TabLayout.new,
  TabPane = TabPane,
}
