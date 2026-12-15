-- MinimapButton.lua
-- Xal's AltiExpress
--
-- The minimap launcher icon, via LibDataBroker + LibDBIcon - the same
-- combination almost every WoW addon with a minimap button uses (bundled in libs\).
--
-- Click opens the settings window.
--
-- The icon is the addon's own cut-out (Icon.png), shown free-shaped using LibDBIcon's
-- SetButtonSize / RemoveButtonBorder / RemoveButtonBackground / SetButtonIcon.
local addonName, addonTable = ...
local MinimapButton = addonTable.MinimapButton

local NAME = "XalsAltiExpress"
local MINIMAP_ICON = "Interface\\AddOns\\XalsAltiExpress\\Icon.png"
local MINIMAP_ICON_SIZE = 34

local function GetDB()
    local db = addonTable.Store.GetDB()
    db.minimap = db.minimap or { hide = false }
    return db
end

function MinimapButton:Register()
    local ldb = LibStub("LibDataBroker-1.1"):NewDataObject(NAME, {
        type = "launcher",
        text = "Xal's AltiExpress",
        icon = MINIMAP_ICON,
        OnClick = function()
            addonTable.SettingsPanel:Open()
        end,
        OnTooltipShow = function(tooltip)
            tooltip:AddLine("Xal's AltiExpress")
            tooltip:AddLine("|cff999999Click|r to open the settings")
        end,
    })

    local icon = LibStub("LibDBIcon-1.0")
    icon:Register(NAME, ldb, GetDB().minimap)

    if icon.SetButtonSize then
        icon:SetButtonSize(NAME, MINIMAP_ICON_SIZE)
        icon:RemoveButtonBorder(NAME)
        icon:RemoveButtonBackground(NAME)
        icon:SetButtonIcon(NAME, MINIMAP_ICON, MINIMAP_ICON_SIZE, "CENTER", 0, 0)
    end
end

-- Backing the settings checkbox - LibDBIcon's own Show/Hide API.
function MinimapButton:SetShown(shown)
    GetDB().minimap.hide = not shown

    local icon = LibStub("LibDBIcon-1.0", true)
    if not icon then return end

    if shown then
        icon:Show(NAME)
    else
        icon:Hide(NAME)
    end
end

function MinimapButton:IsShown()
    return not GetDB().minimap.hide
end
