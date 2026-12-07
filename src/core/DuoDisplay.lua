-- The iOS bridge reports the active display and interface orientation.
-- Ordinary devices and older iOS builds return no Duo configuration.
local DuoDisplay = {}

DuoDisplay.profiles = {
  "foldedPortrait", "foldedLandscape", "unfoldedPortrait", "unfoldedLandscape",
}

DuoDisplay.labels = {
  foldedPortrait = "Folded Portrait",
  foldedLandscape = "Folded Landscape",
  unfoldedPortrait = "Unfolded Portrait",
  unfoldedLandscape = "Unfolded Landscape",
}

function DuoDisplay.profile()
  local system = love and love.system
  return system and system.getDuoDisplay and DuoDisplay.profiles[system.getDuoDisplay()] or nil
end

function DuoDisplay.sideNavigation(profile)
  return profile ~= nil and profile ~= "unfoldedPortrait"
end

function DuoDisplay.railSize(size)
  if size == "compact" then return 0.9 end
  if size == "large" then return 1.35 end
  return 1.1
end

-- Native reports normalized bounds so Metal drawable pixels and LÖVE input
-- units can differ. Reuse the decoded regions until the obstruction changes.
local previousRegions, decodedRegions

function DuoDisplay.reservedRegions()
  local system = love and love.system
  local encoded = system and system.getDuoReservedRegions and system.getDuoReservedRegions()
  if encoded == previousRegions then return decodedRegions end
  previousRegions, decodedRegions = encoded, nil
  if type(encoded) == "string" then
    for x, y, w, h in encoded:gmatch("(%d+),(%d+),(%d+),(%d+)") do
      decodedRegions = decodedRegions or {}
      decodedRegions[#decodedRegions + 1] = {
        x = x / 10000, y = y / 10000, w = w / 10000, h = h / 10000,
      }
    end
  end
  return decodedRegions
end

return DuoDisplay
