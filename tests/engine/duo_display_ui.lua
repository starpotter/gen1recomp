local T = require("tests.harness")
local eq, check = T.eq, T.check
love = require("tests.love_stub")

local device, width, height, reserved
love.system.getOS = function() return "iOS" end
love.system.getDuoDisplay = function() return device end
love.system.getDuoReservedRegions = function() return reserved end
love.graphics.getDimensions = function() return width, height end
love.graphics.getPixelDimensions = love.graphics.getDimensions
love.window.getSafeArea = function() return 8, 12, width - 28, height - 24 end
love.graphics.setLineJoin = love.graphics.setLineJoin or function() end

local DuoDisplay = require("src.core.DuoDisplay")
local Kit = require("src.ui.kit.Kit")
local LauncherView = require("src.import.LauncherView")
local RomImporter = require("src.import.RomImporter")
local TouchControls = require("src.core.TouchControls")
local Editor = require("src.ui.TouchControlsEditor")

local gameTab, gear, sync
local function controls()
  gameTab, gear, sync = nil, nil, nil
  for i = 1, Kit._navN do
    local r = Kit._nav[i]
    if r.id == "tab-game" then gameTab = r end
    if r.id == "gear" then gear = r end
    if r.id == "tab-sync" then sync = r end
  end
end

local imp = RomImporter.new(function() end, { launcher = true })
local sizes = { { 410, 870 }, { 870, 410 }, { 743, 951 }, { 951, 743 } }
for id, size in ipairs(sizes) do
  device, width, height = id, size[1], size[2]
  LauncherView.draw(imp)
  controls()
  check(gameTab and gear and sync, "all navigation actions in " .. DuoDisplay.profile())
  if id ~= 3 then
    local panel = imp._tabRegionRect
    check(gameTab.x >= panel.x + panel.w, "game navigation sits outside the content")
    eq(gameTab.x, gear.x, "settings shares the same sidebar")
    check(gear.x + gear.w <= width - 20 and gear.y + gear.h <= height - 12,
      "last sidebar button stays in the safe area")
  else
    check(gameTab.y < imp._tabRegionRect.y, "unfolded portrait keeps the top navigation")
  end
end

reserved = "8000,3800,2000,1000"
LauncherView.draw(imp)
for i = 1, Kit._navN do
  local r = Kit._nav[i]
  if r.x >= imp._tabRegionRect.x + imp._tabRegionRect.w then
    check(r.y + r.h <= height * 0.38 or r.y >= height * 0.48,
      "sidebar skips the reserved region: " .. r.id)
  end
end
reserved = nil

imp._themeVideoOptions = { duoRailSize = "compact" }
LauncherView.draw(imp)
controls()
local compact = gameTab.w
imp._themeVideoOptions.duoRailSize = "large"
LauncherView.draw(imp)
controls()
check(gameTab.w > compact, "the large setting expands the sidebar")
imp._themeVideoOptions.duoNavigation = "top"
LauncherView.draw(imp)
controls()
check(gameTab.y < imp._tabRegionRect.y, "top preference overrides the right-side navigation")
imp._themeVideoOptions.duoNavigation = nil

-- Modals open across the full safe width and leave the rail unclickable.
LauncherView.draw(imp)
controls()
imp._clickPt = { x = gear.x + gear.w / 2, y = gear.y + gear.h / 2 }
LauncherView.draw(imp)
imp:runActions(imp._uiActions)
check(imp._settings ~= nil, "the rail's settings button opens the original modal")
LauncherView.draw(imp)
imp:_closeSettings()
LauncherView.draw(imp)
require("src.ui.kit.Transition").reset()

device = 1
TouchControls:init()
TouchControls:applyOptions({ touchControls = { layouts = {
  portrait = { positions = { dpad = { x = 0.3, y = 0.6 } }, scale = 1.2 },
  landscape = { scale = 0.8 },
} } })
eq(TouchControls.layouts.foldedPortrait.scale, 1.2, "migrates portrait settings")
eq(TouchControls.layouts.unfoldedLandscape.scale, 0.8, "migrates landscape settings")

local firstX = TouchControls:layout().dpad.cx
TouchControls:setControlCenter("dpad", firstX + 50, height / 2)
TouchControls:setScale(0.9)
local foldedX = TouchControls:layout().dpad.cx
device = 3
eq(TouchControls:layout().dpad.cx, firstX, "pose changes rebuild the same-sized viewport")
eq(TouchControls.scale, 1.2, "unfolded size is independent")
device = 1
eq(TouchControls:layout().dpad.cx, foldedX, "folded placement is restored")

-- A vertical fold in the safe area leaves a control off the fold, and the
-- player's preferred center returns once the region becomes inactive.
reserved = "4900,0,200,10000"
TouchControls:setControlCenter("a", width / 2, height * 0.7)
local a = TouchControls:layout().a
check(a.cx + a.w / 2 <= width * 0.49 or a.cx - a.w / 2 >= width * 0.51,
  "A moves outside the reserved fold")
reserved = nil
check(math.abs(TouchControls:layout().a.cx - width / 2) < 0.01,
  "A returns when the region clears")

local snapshot = TouchControls:config()
device = nil
TouchControls:applyOptions({ touchControls = snapshot })
local roundTrip = TouchControls:config()
for _, key in ipairs(DuoDisplay.profiles) do
  eq(roundTrip.layouts[key].scale, snapshot.layouts[key].scale,
    "saved profile survives a non-Duo build: " .. key)
end
LauncherView.draw(imp)
controls()
check(gameTab.y < imp._tabRegionRect.y, "ordinary iOS keeps its existing navigation")

device, width, height = 1, 410, 870
Editor.load({ version = "red" })
Editor.draw()
check(Editor.rects.flipBar ~= nil, "Duo editor opens in placement mode")
local flip = Editor.rects.flipBar
Editor.mousepressed(flip.x + flip.w / 2, flip.y + flip.h / 2, 1)
Editor.draw()
check(Editor.rects.flipBar.y > flip.y, "editor chrome can move to expose covered areas")
Editor.unload()

T.finish("Duo display UI")
