-- .luacheckrc
-- Xal's AltiExpress
--
-- Scoped to the actual WoW API calls and globals this addon uses - add to
-- `globals`/`read_globals` as new API calls get added, rather than pulling in
-- a giant generic list.
std = "lua51"

-- This addon's own globals: the SavedVariables table and the slash command
-- entries, all of which are genuinely written to.
globals = {
    "XalsAltiExpressDB",
    "StaticPopupDialogs",
    "SLASH_XALSALTIEXPRESS1",
    "SlashCmdList",
}

-- Read-only: real WoW client API/globals.
read_globals = {
    "CreateFrame", "UIParent", "PixelUtil", "Settings", "C_AddOns", "C_Timer", "UISpecialFrames",
    "tinsert", "wipe", "strlower", "strtrim", "LibStub", "GetCursorPosition", "IsControlKeyDown",
    "UnitName", "UnitNameUnmodified", "UnitClass", "UnitLevel", "UnitFactionGroup",
    "GetNormalizedRealmName", "GetRealmName", "GetProfessions", "GetProfessionInfo",
    "Constants", "RAID_CLASS_COLORS", "issecretvalue", "time", "date", "GetTime",
    "MailFrame", "OpenMailFrame", "EnumerateFrames", "TSM_API", "GetScreenWidth",
    "GetInboxNumItems", "GetInboxHeaderInfo", "GetInventoryItemID", "GetInventoryItemLink", "GetDetailedItemLevelInfo","GetSendMailItem", "ClickSendMailItemButton", "ClearSendMail", "SendMail",
    "GetSendMailMoney", "GetSendMailCOD", "GetMoney", "CursorHasItem", "ClearCursor",
    "InCombatLockdown", "ATTACHMENTS_MAX_SEND", "NUM_BAG_SLOTS", "NUM_TOTAL_EQUIPPED_BAG_SLOTS",
    "C_Mail", "C_Container", "C_Item", "C_TradeSkillUI", "C_TooltipInfo", "Enum",
    "GetItemInfoInstant", "GetItemInfo", "GameTooltip", "GameFontHighlightSmall",
    "hooksecurefunc", "strmatch", "GetCoinText", "SetSendMailMoney", "LOCALIZED_CLASS_NAMES_MALE",
    "YES", "NO", "IsShiftKeyDown", "StaticPopup_Show", "SendMailFrame", "UseContainerItem",
    "TooltipDataProcessor", "GetFramesRegisteredForEvent", "UIMenus", "IsPlayerSpell", "UnitGUID", "GetBuildInfo", "RegionalUniqueNamesEnabled", "SendMailNameEditBox", "GetUnitName", "GetCursorInfo", "UIDropDownMenu_Initialize", "ToggleDropDownMenu", "UIDropDownMenu_CreateInfo",
    "UIDropDownMenu_AddButton", "UIDropDownMenu_SetWidth", "UIDropDownMenu_SetText",
    "MoneyInputFrame_GetCopper", "MoneyInputFrame_SetOnValueChangedFunc", "MoneyInputFrame_ResetMoney",
}

-- Third-party libraries are bundled as-is and not ours to lint.
exclude_files = { "libs/**" }

-- Textures/backdrop tables and long chained SetPoint calls read as "unused
-- variable"/line-length noise in generated UI code like this - not real bugs.
-- `addonName` comes from the standard `local addonName, addonTable = ...`
-- header every file carries and is intentionally unused in most of them.
max_line_length = false
unused_args = false
ignore = { "211" }
