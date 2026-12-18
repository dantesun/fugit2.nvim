-- Layout factory for Fugit2 main panels.
--
-- "float" keeps upstream NuiPopup/NuiLayout behavior. "tab" swaps the main
-- panes and layout for normal split windows inside a dedicated tabpage.

local NuiLayout = require "nui.layout"
local NuiPopup = require "nui.popup"

local TabLayout = require "fugit2.view.tab_layout"
local TabPane = TabLayout.TabPane

local M = {}

---@param mode string?
---@return boolean
function M.is_tab(mode)
  return mode == "tab"
end

---@param options table
---@param mode string?
---@return table
function M.popup(options, mode)
  if M.is_tab(mode) then
    return TabPane(options)
  end
  return NuiPopup(options)
end

---@param options table
---@param box table
---@param mode string?
---@return table
function M.layout(options, box, mode)
  if M.is_tab(mode) then
    return TabLayout.new(options, box)
  end
  return NuiLayout(options, box)
end

return M
