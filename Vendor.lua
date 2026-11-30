-- Haulwise: what's safe to sell to the vendor you're standing at.
-- An item is on the list when a vendor pays at least what it brings on the AH after the cut
-- (from a scan in the last week), or it can't go on the AH (soulbound, grey), and nothing of
-- yours needs it: no profession you or your alts have uses it, it isn't for a quest, an upgrade,
-- something you use, an epic, or something you marked to keep. Disenchanting isn't better either.
local _, GP = ...
local L = GP.L

local FRESH = 7 * 86400 -- an AH price older than this doesn't count as "the latest data"

-- Each character's professions are saved at login, so an alt's count even if its profession
-- windows were never opened.
local function saveProfList()
    local c = GP:Char()
    c.profList = {}
    for p in pairs(GP:MyProfessions()) do c.profList[p] = true end
end
GP:On("PLAYER_ENTERING_WORLD", function() C_Timer.After(3, saveProfList) end)
GP:On("SKILL_LINES_CHANGED", saveProfList)

-- Professions you and your alts have (same realm and side).
local function ourProfessions()
    local out = {}
    for p in pairs(GP:MyProfessions()) do out[p] = true end
    for _, c in ipairs(GP:Alts()) do
        for p in pairs(c.profList or {}) do out[p] = true end
        for p in pairs(c.profs or {}) do out[p] = true end
        for _, rec in pairs(c.recipes or {}) do if rec.prof then out[rec.prof] = true end end
    end
    return out
end

-- Which professions use each kind of trade good. A mat of a kind a profession of yours uses is
-- kept even when no recipe we know uses it: we don't know every recipe.
local ANY = { "Alchemy", "Blacksmithing", "Enchanting", "Engineering", "Leatherworking", "Tailoring",
              "Jewelcrafting", "Inscription", "Cooking", "First Aid" }
local BY_KIND = {
    [1] = { "Engineering" }, [2] = { "Engineering" }, [3] = { "Engineering" },        -- parts, explosives, devices
    [4] = { "Jewelcrafting" },
    [5] = { "Tailoring", "First Aid" },                                                -- cloth
    [6] = { "Leatherworking" },
    [7] = { "Blacksmithing", "Engineering", "Mining", "Jewelcrafting" },               -- metal and stone
    [8] = { "Cooking" },                                                               -- meat
    [9] = { "Alchemy", "Inscription" },                                                -- herbs
    [12] = { "Enchanting" },
}
local function kindUsedByUs(info, profs)
    local class, sub = info and info.classID, info and info.subclassID
    if class ~= 7 and class ~= 5 and class ~= 3 then return false end
    for _, p in ipairs((class == 7 and BY_KIND[sub]) or ANY) do
        if profs[p] then return true end
    end
    return false
end

-- Does a profession of yours or your alts' use it? (A recipe you know, or one others shared in a
-- profession you have.) Returns the first such recipe's name and profession.
function GP:UsedByOurProfessions(id, profs)
    profs = profs or ourProfessions()
    for _, c in ipairs(self:CraftsUsing(id)) do
        if c.who or (c.prof and profs[c.prof]) then return c.name or "?", c.prof end
    end
    local v = self.ReagentVerdict and self:ReagentVerdict(id)
    if v and v.keep then return v.text end
    return nil
end

-- The list: { bag, slot, id, link, count, unit, total, why }, best first, and the total.
function GP:VendorSafeItems()
    local profs = ourProfessions()
    local out, total = {}, 0
    for _, r in ipairs(self:BagItems()) do
        local vendor = r.d and r.d.vendor or 0
        if vendor > 0 and r.src == "V" then
            local protect = r.protect
            -- Crafting materials are protected everywhere else; here they may go when no
            -- profession of yours uses them.
            local craftMat = protect == L["crafting material"] or protect == L["reagent"] or protect == L["gem"]
                or protect == "reagent" or protect == L["recipe"]
            if craftMat and not self:UsedByOurProfessions(r.id, profs) and not kindUsedByUs(r.info, profs) then protect = nil end
            local class = r.info and r.info.classID
            -- Never: recipes (a profession of yours may learn it), consumables you can use
            -- (potions, food), and anything a quest needs, also one you haven't picked up yet.
            if class == 9 then protect = protect or "recipe" end
            if class == 0 and (r.quality or 1) >= 1 then protect = protect or "consumable" end
            if not protect and self.QuestsNeeding and #self:QuestsNeeding(r.id) > 0 then protect = "quest" end
            if not protect then
                local why
                local ah, age = r.d.ah, r.d.ahAge
                if (r.quality or 1) == 0 then
                    why = "grey"
                elseif r.bound or (r.info and r.info.bindType == 1) then
                    why = "bound"
                elseif ah and age and age <= FRESH and vendor >= ah then
                    why = "ah"
                end
                if why then
                    out[#out + 1] = { bag = r.bag, slot = r.slot, id = r.id, link = r.link, count = r.count,
                                      unit = vendor, total = vendor * r.count, why = why, ah = ah, quality = r.quality }
                    total = total + vendor * r.count
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.total ~= b.total then return a.total > b.total end
        return a.id < b.id
    end)
    return out, total
end

-- Sell up to 12 (what buyback keeps), so a mistake can still be bought back.
function GP:SellVendorSafe(only)
    if not self.atMerchant then return 0 end
    local list = only and { only } or self:VendorSafeItems()
    local sold, money = 0, 0
    for _, r in ipairs(list) do
        if sold >= 12 then break end
        local bag, slot = GP.FindInBags(r.id, r.link)
        if bag then
            C_Container.UseContainerItem(bag, slot)
            sold, money = sold + 1, money + r.total
        end
    end
    if sold > 0 then GP.Print(string.format(L["Sold %d items for %s. You can buy them back from the vendor's Buyback tab."], sold, GP.Coins(money))) end
    return sold
end

-- The panel ------------------------------------------------------------------------------------

local panel
local WIDTH, INNER, MAX_LIST = 380, 380 - 24 - 22, 360

local function build()
    panel = GP.Panel("HaulwiseVendorSafe", WIDTH, 120, L["Safe to vendor"])
    panel.rows = {}
    panel.sell = GP.FlatButton(panel, L["Sell these"], 120, 24)
    panel.sell:SetPoint("TOPLEFT", 12, -32)
    panel.sell:SetPrimary(true)
    panel.sell:SetScript("OnClick", function()
        GP:SellVendorSafe()
        C_Timer.After(0.8, function() GP:ShowVendorSafe() end)
    end)
    panel.sell:HookScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_TOP")
        GameTooltip:AddLine(L["Sells up to 12 at a time, so all of them can still be bought back from the vendor's Buyback tab."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    panel.sell:HookScript("OnLeave", function() GameTooltip:Hide() end)
    panel.total = panel:CreateFontString(nil, "OVERLAY", "HaulwiseFontSmallGold")
    panel.total:SetPoint("LEFT", panel.sell, "RIGHT", 10, 0)
    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -64)
    scroll:SetPoint("RIGHT", panel, "RIGHT", -32, 0)
    scroll.scrollBarHideable = true
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(INNER, 10)
    scroll:SetScrollChild(child)
    panel.scroll, panel.child = scroll, child
    panel.note = panel:CreateFontString(nil, "OVERLAY", "HaulwiseFontSmall")
    panel.note:SetJustifyH("LEFT")
    panel.note:SetWidth(WIDTH - 24)
    panel.note:SetTextColor(0.55, 0.54, 0.5)
    panel.note:SetPoint("BOTTOMLEFT", 12, 10)
    panel.note:SetText(L["No profession of yours or your alts' uses these, and a vendor pays at least what the AH would after its cut (last week's scans). Click one to sell just that."])
end

local WHY = {}
function GP:ShowVendorSafe()
    if not self.atMerchant then if panel then panel:Hide() end return false end
    local list, total = self:VendorSafeItems()
    if #list == 0 then if panel then panel:Hide() end return false end
    if not panel then build() end
    local f = panel
    WHY.grey, WHY.bound, WHY.ah = L["junk"], L["can't go on the AH"], L["vendor pays more"]
    for _, r in ipairs(f.rows) do r:Hide() end
    f.total:SetText(string.format(L["%d items: %s"], #list, GP.Coins(total, true)))
    local y = 0
    for i, k in ipairs(list) do
        local r = f.rows[i]
        if not r then r = GP.ItemRow(f.child, INNER); f.rows[i] = r end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, y)
        r:SetItem(k.id, k.link, nil, k.count)
        r.right:SetWidth(0)
        r.right:SetWordWrap(false)
        r.right:SetText(GP.Coins(k.total, true) .. "  |cff8a8880" .. (WHY[k.why] or "") .. "|r")
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r:SetScript("OnClick", function(_, button)
            if button == "RightButton" then
                GP.db.keep[k.id] = true   -- never offered again (Bags tab: shift-click to undo)
                GP.Print(string.format(L["%s is kept: Haulwise won't offer it for selling or deleting (shift-click it on the Bags tab to undo)."], GP.ItemInfo(k.id) or ("#" .. k.id)))
                GP:ShowVendorSafe()
                return
            end
            GP:SellVendorSafe(k)
            C_Timer.After(0.8, function() GP:ShowVendorSafe() end)
        end)
        r.tip = function(t)
            if k.link then t:SetHyperlink(k.link) else t:SetItemByID(k.id) end
            t:AddLine(" ")
            if k.why == "ah" then
                t:AddLine(string.format(L["|cffffd700Haulwise|r: a vendor pays %s each, the AH about %s after its cut."],
                    GP.Coins(k.unit), GP.Coins(k.ah or 0)), 1, 1, 1, true)
            end
            t:AddLine(L["Click to sell it. Right-click to keep it: it's never offered again."], 0.4, 0.8, 1, true)
        end
        r:Show()
        y = y - 22
    end
    local listH = -y + 4
    f.child:SetHeight(listH)
    local shown = math.min(listH, MAX_LIST)
    f.scroll:SetHeight(shown)
    local bar = f.scroll.ScrollBar
    if type(bar) == "table" and bar.Hide then if listH > MAX_LIST then bar:Show() else bar:Hide() end end
    f:SetHeight(64 + shown + 8 + (f.note:GetStringHeight() or 24) + 12)
    if not f:IsShown() then
        f:ClearAllPoints()
        local pos = GP.db.positions and GP.db.positions.HaulwiseVendorSafe
        if pos then
            f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
        elseif MerchantFrame and MerchantFrame:IsShown() then
            f:SetPoint("TOPLEFT", MerchantFrame, "TOPRIGHT", 6, 0)
        else
            f:SetPoint("LEFT", UIParent, "LEFT", 40, 60)
        end
    end
    f:Show()
    return true
end

GP:On("MERCHANT_SHOW", function()
    if GP.db.settings.vendorSafeAtMerchant then C_Timer.After(0.6, function() GP:ShowVendorSafe() end) end
end)
GP:On("MERCHANT_CLOSED", function() if panel then panel:Hide() end end)
GP:On("BAG_UPDATE_DELAYED", function()
    if panel and panel:IsShown() then C_Timer.After(0.5, function() GP:ShowVendorSafe() end) end
end)
