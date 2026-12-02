-- Haulwise: main window. Flat dark panel, gold accents, item icons, coin icons and value bars.
local _, GP = ...
local L = GP.L

local W, H = 960, 560
local ROWS, ROW_H, MAX_ROWS = 15, 22, 45
local FLAT = { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 }
local GOLD = { 1, 0.82, 0.25 }
local C = {
    bg = { 0.055, 0.058, 0.07, 0.96 }, header = { 0.09, 0.09, 0.105, 1 }, border = { 0.5, 0.4, 0.18, 1 },
    line = { 1, 1, 1, 0.05 }, zebra = { 1, 1, 1, 0.025 }, hover = { 1, 0.82, 0.25, 0.09 },
    bar = { 1, 0.78, 0.2, 0.16 }, barNeg = { 1, 0.3, 0.25, 0.16 },
}
-- tip: the question each tab answers, shown when you point at it.
local TABS = {
    { key = "farm",  label = L["Farm"],  icon = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01", tip = L["Where do I make the most gold per hour? Mobs and zones ranked from real drops."] },
    { key = "bags",  label = L["Bags"],  icon = "Interface\\Icons\\INV_Misc_Bag_08", tip = L["What do I own and what is it worth? Your bags with what to sell, auction or disenchant, and everything all your characters own."] },
    { key = "gear",  label = L["Gear"],  icon = "Interface\\Icons\\INV_Chest_Chain", tip = L["Which gear is an upgrade for me or my alts, also for sale on the auction house?"] },
    { key = "craft", label = L["Craft"], icon = "Interface\\Icons\\Trade_BlackSmithing", tip = L["What should I craft and learn? Profit, the cheapest way to skill up, and recipes worth learning."] },
    { key = "ah",    label = L["Auction House"], icon = "Interface\\Icons\\INV_Misc_Coin_02", tip = L["What should I buy and sell? Deals right now, how prices are moving, and what you've sold."] },
}

-- Formatting ------------------------------------------------------------------------------

local COIN = "|TInterface\\MoneyFrame\\UI-%sIcon:11:11:1:0|t"
local GI, SI, CI = COIN:format("Gold"), COIN:format("Silver"), COIN:format("Copper")

-- Money with coin icons. short = drop copper once there's gold.
function GP.Coins(copper, short)
    local neg = copper and copper < 0
    copper = math.floor(math.abs(copper or 0) + 0.5)
    local g, s, c = math.floor(copper / 10000), math.floor(copper % 10000 / 100), copper % 100
    local out
    if g > 0 then
        out = short and string.format("%d%s %d%s", g, GI, s, SI) or string.format("%d%s %d%s %d%s", g, GI, s, SI, c, CI)
    elseif s > 0 then
        out = string.format("%d%s %d%s", s, SI, c, CI)
    else
        out = string.format("%d%s", c, CI)
    end
    return neg and ("|cffff6b5b-|r" .. out) or out
end
local Coins = GP.Coins

local function pct(x, signed)
    if not x then return "|cff666666–|r" end
    local s = string.format("%s%.0f%%", (signed and x > 0) and "+" or "", x * 100)
    if not signed then return s end
    if x >= 0.05 then return "|cff5fd35f" .. s .. "|r" elseif x <= -0.05 then return "|cffff6b5b" .. s .. "|r" end
    return "|cffaaaaaa" .. s .. "|r"
end

local function grey(s) return "|cff8a8880" .. s .. "|r" end

local function itemName(id)
    local name, quality = GP.ItemInfo(id)
    if not name then return L["item #"] .. id end
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
    return (c and c.hex or "|cffffffff") .. name .. "|r"
end

local function ago(sec)
    if not sec then return "?" end
    if sec < 3600 then return string.format(L["%d min ago"], math.max(1, math.floor(sec / 60))) end
    if sec < 86400 then return string.format(L["%dh ago"], math.floor(sec / 3600)) end
    return string.format(L["%dd ago"], math.floor(sec / 86400))
end

local function confColor(k)
    if k < 30 then return "|cffff6b5b" elseif k < 100 then return "|cffffd060" end
    return "|cff5fd35f"
end

-- Small widgets -----------------------------------------------------------------------------

local function tex(parent, layer, color)
    local t = parent:CreateTexture(nil, layer)
    t:SetColorTexture(unpack(color))
    return t
end

local function tip(owner, fn)
    owner:SetScript("OnEnter", function(self)
        if self.hoverBg then self.hoverBg:Show() end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        fn(GameTooltip, self)
        GameTooltip:Show()
    end)
    owner:SetScript("OnLeave", function(self)
        if self.hoverBg then self.hoverBg:Hide() end
        GameTooltip:Hide()
    end)
end

local function flatButton(parent, text, w)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w, 22)
    b:SetBackdrop(FLAT)
    b:SetBackdropColor(0.14, 0.12, 0.08, 1)
    b:SetBackdropBorderColor(0.42, 0.33, 0.15, 1)
    b.hoverBg = tex(b, "HIGHLIGHT", { 1, 0.82, 0.25, 0.10 })
    b.hoverBg:SetAllPoints()
    b.label = b:CreateFontString(nil, "OVERLAY", "HaulwiseFontSmallGold")
    b.label:SetPoint("CENTER")
    b.label:SetText(text)
    function b:SetLabel(t) self.label:SetText(t) end
    function b:SetPrimary(on)
        if on then self:SetBackdropColor(0.16, 0.3, 0.12, 1); self:SetBackdropBorderColor(0.35, 0.7, 0.3, 1)
        else self:SetBackdropColor(0.14, 0.12, 0.08, 1); self:SetBackdropBorderColor(0.42, 0.33, 0.15, 1) end
    end
    return b
end

-- A flat toggle: small square that fills gold when on.
local function toggle(parent, label, get, set, tipText)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(18)
    local box = CreateFrame("Frame", nil, b, "BackdropTemplate")
    box:SetSize(12, 12)
    box:SetPoint("LEFT", 0, 0)
    box:SetBackdrop(FLAT)
    box:SetBackdropColor(0.1, 0.1, 0.1, 1)
    box:SetBackdropBorderColor(0.5, 0.42, 0.2, 1)
    local fill = tex(box, "ARTWORK", { GOLD[1], GOLD[2], GOLD[3], 1 })
    fill:SetPoint("TOPLEFT", 3, -3)
    fill:SetPoint("BOTTOMRIGHT", -3, 3)
    local fs = b:CreateFontString(nil, "OVERLAY", "HaulwiseFontSmall")
    fs:SetPoint("LEFT", box, "RIGHT", 6, 0)
    fs:SetText(label)
    b:SetWidth(fs:GetStringWidth() + 26)
    b.sync = function() fill:SetShown(get() and true or false) end
    b:SetScript("OnClick", function() set(not get()); GP:RefreshUI() end)
    tip(b, function(t) t:AddLine(tipText, 1, 1, 1, true) end)
    return b
end

-- Tabs: what each one shows -------------------------------------------------------------------

local S = function() return GP.db.settings end
local TAB = {}

-- A tab can have more than one view (Gear: your bags / the AH). The view is TAB["gear_ah"] etc.
local plural = GP.Plural

-- Tabs that are views now (0.20.0): a saved tab from before opens where it went.
local MOVED = { deals = { "ah" }, market = { "ah", "prices" }, recipes = { "craft", "recipes" }, holdings = { "bags", "holdings" } }
local function migrateTab()
    local s = S()
    local m = MOVED[s.tab]
    if not m then return end
    s.views = s.views or {}
    local wasSales = s.views.market == "sales"
    s.views.market = nil
    s.tab = m[1]
    s.views[m[1]] = (m[1] == "ah" and wasSales) and "sales" or m[2]
end

local function current()
    migrateTab()
    local tab = TAB[S().tab] and S().tab or "farm"
    local v = S().views and S().views[tab]
    if v and TAB[tab .. "_" .. v] then return tab .. "_" .. v end
    return tab
end
-- The controls under the main tabs ------------------------------------------------------------
-- Each tab says what it needs, and they always sit in the same places:
--   views    the lists a tab can show, as small tabs on the left (Farm: Mobs | Zones)
--   pickers  "Profession: All" style menus: pick one of a few choices
--   options  one Options menu with the switches that change what the list counts or shows
--   actions  buttons that do something, on the right
--   heroAction  a button in the hero line, for the one thing the line is about
-- Settings that change what Haulwise does elsewhere (popups, the mailbox) live in the settings
-- window, not here.

local VIEWS = {
    farm = { { nil, L["Mobs"], L["Every mob, ranked by gold per hour."] },
             { "zones", L["Zones"], L["Rank zones instead of single mobs: the best gold per hour in each zone."] },
             { "sessions", L["Sessions"], L["Your saved farm sessions: where, how long, and what each earned per hour."] } },
    craft = { { nil, L["Best profit"], L["What's profitable to craft and sell on the auction house."] },
              { "skill", L["Skill up"], L["Show the cheapest recipes to raise your professions right now, instead of the most profitable ones."] },
              { "vendor", L["Vendor flips"], L["Crafts a vendor buys for more than the mats cost on the AH, and the most you can pay for the main mat."] },
              { "enchants", L["Enchant requests"], L["Counts the enchants people ask for in trade chat while you're in a city. It's an estimate, not sales: many ask by whisper, others answer first, and the words in chat are guessed at. Nothing about who asked is saved."] },
              { "recipes", L["Recipes"], L["Recipes you don't know yet, ranked by profit, with where to get them."] } },
    gear = { { nil, L["Your gear"], L["Gear in your bags that's an upgrade for you or one of your alts."] },
             { "ah", L["On the AH"], L["Show gear upgrades for you and your alts that are for sale on the auction house (from your last full scan), ranked by how much upgrade each gold buys."] } },
    bags = { { nil, L["Bags"], L["What's in your bags, what it's worth, and whether to sell, auction or disenchant it."] },
             { "holdings", L["Holdings"], L["What all your characters own, in bags, bank, mail and on the auction house."] } },
    ah = { { nil, L["Deals"], L["What's cheap on the auction house right now, worth buying to resell or vendor."] },
           { "prices", L["Prices"], L["How prices are moving on your auction house, from your scans."] },
           { "sales", L["Your sales"], L["What you've sold on the auction house and earned, from the invoices in your mail."] } },
}
local function setView(tab, view)
    S().views = S().views or {}
    S().views[tab] = view
    GP.scrollToTop = true
end

-- An Options switch: { label, setting, tip, shown-when }.
local function option(label, key, tipText, shown) return { label, key, tipText, shown } end

-- Profession filter (Craft, Skill up, Recipes). Kept per character, since each has its own.
local function profFilter() return GP:Char().profFilter end
local function byProf(rows)
    local p = profFilter()
    if not p then return rows end
    local out = {}
    for _, r in ipairs(rows) do if r.prof == p then out[#out + 1] = r end end
    return out
end
local function profPicker()
    return {
        label = function() local p = profFilter(); return L["Profession: "] .. (p and L[p] or L["All"]) end,
        items = function()
            local list = {}
            for name in pairs(GP:MyProfessions()) do if GP.RECIPE_SUBCLASS[name] then list[#list + 1] = name end end
            table.sort(list)
            local cur = profFilter()
            local out = { { text = L["All"], value = false, checked = cur == nil } }
            for _, n in ipairs(list) do out[#out + 1] = { text = L[n], value = n, checked = cur == n } end
            return out
        end,
        pick = function(v) GP:Char().profFilter = v or nil; GP.scrollToTop = true end,
        tip = L["Show one profession, or all of them."],
    }
end

local function trainerAction()
    return { label = L["Find trainer"], click = function() GP:FindTrainer(profFilter()) end,
             tip = L["Set a waypoint to the nearest trainer for your profession (the one picked with Profession, or the one that needs training). It looks for a trainer that teaches your next rank."] }
end
local function shoppingAction()
    return { label = L["Shopping list"], click = function() GP:ToggleShopping() end,
             tip = L["Your shopping list: reagents for the crafts you picked, what you have and where to buy the rest."] }
end

local function rankPicker()
    return {
        label = function() return L["Rank by: "] .. (S().sortBy == "est" and L["Expected"] or L["Safe"]) end,
        items = function()
            return { { text = L["Safe"], value = "safe", checked = S().sortBy ~= "est",
                       tip = L["Ranks by the low end of each drop chance, so a lucky streak can't put a mob on top."] },
                     { text = L["Expected"], value = "est", checked = S().sortBy == "est", tip = L["Ranks by the average."] } }
        end,
        -- Picking a ranking undoes a column you clicked, so the list follows what the button says.
        pick = function(v) S().sortBy = v; if S().sorts then S().sorts[current()] = nil end end,
        tip = L["Safe ranks by the low end of each drop chance, so a lucky streak can't put a mob on top. Expected ranks by the average."],
    }
end

-- Farm: every mob, only the ones somebody has farmed, or only the estimates.
local function showPicker()
    local NAMES = { real = L["Farmed"], est = L["Estimates"] }
    return {
        label = function() return L["Show: "] .. (NAMES[S().farmData] or L["All mobs"]) end,
        items = function()
            local cur = S().farmData
            return {
                { text = L["All mobs"], value = false, checked = cur == nil,
                  tip = L["Mobs with real kills and estimates together. Under Safe, an estimate counts for less."] },
                { text = L["Farmed"], value = "real", checked = cur == "real",
                  tip = L["Only mobs that you or players who share have killed: real drop rates."] },
                { text = L["Estimates"], value = "est", checked = cur == "est",
                  tip = L["Only mobs nobody has farmed yet, from Classic's loot tables (Haulwise Data). Worth a try, then your kills tell the truth."] },
            }
        end,
        pick = function(v) S().farmData = v or nil; GP.scrollToTop = true end,
        tip = L["Real kills, estimates from loot tables, or both."],
    }
end

local function zonePicker()
    return {
        label = function()
            local z = S().farmZone
            return L["Zone: "] .. (z == nil and L["All"] or (z == "here" and L["Where you are"]) or GP.ZoneName(z))
        end,
        items = function()
            local z = S().farmZone
            local out = { { text = L["All zones"], value = false, checked = z == nil },
                          { text = L["Where you are"], value = "here", checked = z == "here" } }
            if z and z ~= "here" then out[#out + 1] = { text = GP.ZoneName(z), value = z, checked = true } end
            return out
        end,
        pick = function(v) S().farmZone = v or nil; GP.scrollToTop = true end,
        tip = L["Only show mobs from one zone: the zone you're in, or the one you clicked in Zones."],
    }
end

local function weightsPicker()
    return {
        label = function()
            local label = GP:WeightsLabel()
            if #label > 26 then label = label:sub(1, 25) .. "…" end
            return L["Weights: "] .. label
        end,
        items = function() return GP:WeightChoices() end,
        pick = function(v) GP:SetWeights(v) end,
        tip = L["How gear is judged: Pawn's scales, or Haulwise's own stat weights for one of your specs."],
    }
end

local function stepsPicker(prefix, key, steps, default, anyLabel, tipText)
    return {
        label = function()
            local m = S()[key] or default
            return prefix .. ((m == 0 and anyLabel) or Coins(m, true))
        end,
        items = function()
            local m, out = S()[key] or default, {}
            for _, v in ipairs(steps) do
                out[#out + 1] = { text = (v == 0 and anyLabel) or Coins(v, true), value = v, checked = v == m }
            end
            return out
        end,
        pick = function(v) S()[key] = v end,
        tip = tipText,
    }
end

TAB.farm = {
    keepFor = 3,
    cols = {
        { key = "name", title = L["Mob"], w = 196, icon = true },
        { key = "zone", title = L["Zone"], w = 118 },
        { key = "lvl", title = L["Lvl"], w = 50, align = "CENTER" },
        { key = "kills", title = L["Kills"], w = 52, align = "RIGHT" },
        { key = "kph", title = L["Kills/h"], w = 56, align = "RIGHT" },
        { key = "perKill", title = L["Per kill"], w = 86, align = "RIGHT" },
        { key = "est", title = L["Gold/h"], w = 108, align = "RIGHT", bar = true },
        { key = "safe", title = L["Safe/h"], w = 92, align = "RIGHT" },
        { key = "top", title = L["Main earner"], w = 130 },
    },
    rows = function() return GP:Rank(GP:FarmZoneFilter()) end,
    bar = function(r) return r.est end,
    cells = function(r)
        local top = r.lines[1]
        local share = top and r.est > 0 and top.perHour / r.est or 0
        local lv = r.minL and (r.minL == r.maxL and tostring(r.minL) or (r.minL .. "-" .. r.maxL)) or "?"
        local earner = top and (itemName(top.id) .. grey(string.format(" %d%%", share * 100))) or grey("coins")
        if top and top.craft and not top.crafted then earner = earner .. L[" |cff88ccffcraft↑|r"] end
        return {
            name = r.name, icon = GP.MobIcon(r.npc) or "Interface\\Icons\\INV_Misc_QuestionMark", portrait = GP.MobDisplay(r.npc),
            zone = grey(GP.ZoneName(r.zone)), lvl = lv,
            kills = r.estOnly and grey(L["est."]) or (confColor(r.kills) .. r.kills .. "|r"),
            kph = r.measured and tostring(math.floor(r.kph + 0.5)) or grey("~" .. math.floor(r.kph + 0.5)),
            perKill = Coins(r.perKill), est = ((r.kills < 10 or r.estOnly) and grey("~") or "") .. Coins(r.est, true),
            safe = grey(Coins(r.safe, true)), top = earner,
        }
    end,
    hero = function(rows)
        -- The best by the ranking (not by a column you clicked), and not a mob with 1 or 2 kills
        -- whose one lucky drop makes it look great, when something better known is there.
        local metric = S().sortBy == "est" and "est" or "safe"
        local b
        for _, r in ipairs(rows) do
            if (r.estOnly or r.kills >= 3) and (not b or (r[metric] or 0) > (b[metric] or 0)) then b = r end
        end
        b = b or rows[1]
        local zone = GP:FarmZoneFilter()
        if not b then return zone and (L["No mobs recorded in "] .. GP.ZoneName(zone) .. L[" yet."]) or nil end
        local text = string.format(L["%s  |cffffffff%s|r in %s   %s/h  %s"], zone and L["Best farm here:"] or L["Best farm right now:"],
            b.name, GP.ZoneName(b.zone), Coins(b.est, true), grey(L["(safe "] .. Coins(b.safe, true) .. "/h)"))
        local hidden = zone and GP:FarmHiddenElsewhere(zone) or 0
        local realHere = false
        for _, r in ipairs(rows) do if not r.estOnly then realHere = true; break end end
        if hidden > 0 and (b.estOnly or not realHere) then
            -- Only guesses here, while real data waits elsewhere: say how to see it.
            text = text .. "  " .. string.format(L["|cff5fd35f%s in other zones: set Zone to All|r"], plural(hidden, "mob"))
        elseif b.estOnly then
            -- The top is a guess: name the best mob with real kills too.
            local key = S().sortBy == "est" and "est" or "safe"
            local real
            for _, r in ipairs(rows) do
                if not r.estOnly and r.kills >= 3 and (not real or (r[key] or 0) > (real[key] or 0)) then real = r end
            end
            text = text .. "  " .. grey(L["estimate"])
            if real then
                text = text .. grey("   ·   ") .. string.format(L["farmed: |cffffffff%s|r %s/h"], real.name, Coins(real[key], true))
            end
        elseif b.kills < 30 then
            local word, color = GP.Confidence(b.kills)
            text = text .. "  " .. color .. string.format(L["%s, %s"], word, plural(b.kills, "kill")) .. "|r"
        end
        return text
    end,
    empty = function()
        local zone = GP:FarmZoneFilter()
        if zone then
            local hidden = GP:FarmHiddenElsewhere(zone)
            local more = hidden > 0 and ("\n" .. string.format(L["%s with real kills are in other zones."], plural(hidden, "mob"))) or ""
            return L["Nothing farmed in this zone yet, by you or the players who share.\n\nSet |cffffd040Zone|r to All to see the best farms everywhere."] .. more
        end
        return L["No kills recorded yet.\n\nGo farm and loot what you kill. Every mob you loot shows up here, with its real drop chances, how fast you kill it and what it's worth at your auction house."]
    end,
    tooltip = function(t, r)
        t:AddLine(r.name, GOLD[1], GOLD[2], GOLD[3])
        t:AddDoubleLine(L["Where"], GP.ZoneName(r.zone), 0.7, 0.7, 0.7, 1, 1, 1)
        local word, color = GP.Confidence(r.kills)
        local others = math.max(0, r.kills - (r.own or r.kills))
        local basis
        if r.estOnly then basis = L["an estimate (classic loot tables)"]
        elseif others > 0 then basis = string.format(L["%d kills (%d yours, %d from other players)"], r.kills, r.own or 0, others)
        else basis = string.format(L["%d kills, all yours"], r.kills) end
        if r.estimated and not r.estOnly then basis = basis .. L[" + an estimate"] end
        t:AddDoubleLine(L["Based on"], basis, 0.7, 0.7, 0.7, 1, 1, 1)
        if r.estOnly then
            t:AddDoubleLine(L["How sure"], L["|cffff9944estimate|r"], 0.7, 0.7, 0.7)
        else
            t:AddDoubleLine(L["How sure"], color .. word .. "|r", 0.7, 0.7, 0.7)
        end
        t:AddDoubleLine(L["Kills per hour"], r.measured and string.format(L["%d (timed)"], r.kph) or string.format(L["~%d (not timed yet)"], r.kph), 0.7, 0.7, 0.7, 1, 1, 1)
        t:AddDoubleLine(L["Coins per kill"], Coins(r.coinsPerKill), 0.7, 0.7, 0.7, 1, 1, 1)
        t:AddLine(" ")
        t:AddDoubleLine(L["Drop  (chance, 95% range)"], L["per hour"], GOLD[1], GOLD[2], GOLD[3], GOLD[1], GOLD[2], GOLD[3])
        for i, l in ipairs(r.lines) do
            if i > 12 then t:AddLine(string.format(L["...and %d more"], #r.lines - 12), 0.6, 0.6, 0.6); break end
            local tag = l.kind == "gather" and L[" |cff88ccff(skin/gather)|r"] or l.kind == "pickpocket" and L[" |cffcc88ff(pickpocket)|r"] or ""
            local right = Coins(l.perHour, true)
            if l.thin then right = right .. L[" |cffff9944thin|r"] end
            if not l.priced then right = right .. (l.vendor > 0 and grey(L[" vendor"]) or L[" |cffff6b5bno price|r"]) end
            t:AddDoubleLine(string.format("|T%s:14|t %s%s %s", GP.ItemIcon(l.id), itemName(l.id), tag,
                grey(string.format("%.0f%% (%.0f-%.0f)", l.chance * 100, l.lo * 100, l.hi * 100))), right)
            if l.craft then
                t:AddLine(string.format(L["      |cff88ccffCraft into %s: %s per unit instead of %s|r"], l.craftName or "?", Coins(l.craft), Coins(l.unit)))
            end
        end
        if r.estOnly then
            t:AddLine(" ")
            t:AddLine(L["Nobody has shared kills of this mob yet, so these are Classic's loot tables. Forever may differ: your kills, and every kill anyone shares, replace the estimate."], 1, 0.6, 0.3, true)
        elseif r.kills < 30 then
            t:AddLine(" ")
            t:AddLine(L["Few kills so far: drop chances can still move a lot. Every kill anyone shares makes this surer."], 1, 0.45, 0.4, true)
        end
    end,
    pickers = { rankPicker(), showPicker(), zonePicker() },
    options = {
        option(L["Hide mobs above my level"], "levelWindow", L["Hide mobs more than 2 levels above you, and mobs nobody has killed yet that are more than 10 levels below you."]),
        option(L["Community data"], "useShared", L["Add everyone's pooled kills (shipped with the addon) and friends' imports to your own."]),
        option(L["Skinning/gathering"], "includeGather", L["Count skinning, mining and herbing off corpses."], function() return GP:PlayerHasGathering() end),
        option(L["Pickpocket"], "includePickpocket", L["Add the coins and items you pickpocket."], function() return GP:PlayerIsRogue() end),
        option(L["Value as crafted"], "valueAsCrafted", L["Value drops at what they're worth after you craft them (e.g. cooked), when that's more than selling raw."]),
    },
}

-- Sells/day as a short cell: "~12", "<1", or an orange 0 when nothing sold in the scans.
local function demandCell(id)
    local per, _, label = GP:SellSpeed(id)
    if not per then return grey("–") end
    if label == "none" then return "|cffff99440|r" end
    if per < 1 then return "|cffffd060<1|r" end
    return (label == "fast" and "|cff5fd35f~" or "~") .. math.floor(per + 0.5) .. (label == "fast" and "|r" or "")
end

TAB.craft = {
    cols = {
        { key = "name", title = L["Recipe"], w = 230, icon = true },
        { key = "prof", title = L["Profession"], w = 112 },
        { key = "cost", title = L["Reagents"], w = 100, align = "RIGHT" },
        { key = "sell", title = L["Sells for"], w = 100, align = "RIGHT" },
        { key = "profit", title = L["Profit"], w = 112, align = "RIGHT", bar = true },
        { key = "margin", title = L["Margin"], w = 64, align = "RIGHT" },
        { key = "demand", title = L["Sells/day"], w = 64, align = "RIGHT" },
        { key = "perDay", title = L["Up to/day"], w = 90, align = "RIGHT" },
        { key = "trend", title = L["7 days"], w = 56, align = "RIGHT" },
    },
    rows = function() return byProf(GP:CraftRows()) end,
    bar = function(r) return #r.missing > 0 and 0 or r.profit end,
    cells = function(r)
        local name = (r.outQty > 1 and string.format("%s x%g", itemName(r.out), r.outQty) or itemName(r.out))
        if r.usesFarm then name = name .. L[" |cff88ccfffarm|r"] end
        return {
            name = name, icon = GP.ItemIcon(r.out), prof = grey(r.prof and L[r.prof] or ""),
            cost = #r.missing > 0 and L["|cffff9944no price|r"] or Coins(r.cost, true),
            sell = Coins(r.sell, true),
            profit = #r.missing > 0 and "|cffff9944?|r" or Coins(r.profit, true),
            margin = #r.missing > 0 and grey("–") or pct(r.margin, true), demand = demandCell(r.out), trend = pct(r.trend, true),
            perDay = r.profitDay and ("|cff5fd35f+|r" .. Coins(r.profitDay, true)) or grey("–"),
        }
    end,
    hero = function(rows)
        local b, unpriced = nil, 0
        for _, r in ipairs(rows) do
            if #r.missing > 0 then unpriced = unpriced + 1
            elseif not b or (r.profitDay or 0) > (b.profitDay or 0) or ((r.profitDay or 0) == (b.profitDay or 0) and r.profit > b.profit) then b = r end
        end
        local tail = unpriced > 0 and grey(string.format(L["   ·   %d need a reagent price: visit a trade goods vendor or scan the AH"], unpriced)) or ""
        if not b or b.profit <= 0 then return unpriced > 0 and grey(string.format(L["%s a reagent price: visit a trade goods vendor (thread, dyes...) or scan the AH."], plural(unpriced, "recipe needs", "recipes need"))) or nil end
        local daily = b.profitDay and grey("  ·  ") .. string.format(L["up to |cff5fd35f+%s|r a day"], Coins(b.profitDay, true)) or ""
        return string.format(L["Best craft:  %s   |cff5fd35f+%s|r each%s"], itemName(b.out), Coins(b.profit, true), daily .. tail)
    end,
    empty = L["No recipes yet.\n\nOpen each of your profession windows once. Haulwise reads your recipes and works out what every craft costs and earns at your auction house."],
    click = function(r)
        if IsShiftKeyDown and IsShiftKeyDown() then GP:SearchAH(r.out) else GP:AddToShopping(r.key, 1) end
    end,
    tooltip = function(t, r)
        t:SetItemByID(r.out)
        t:AddLine(" ")
        t:AddDoubleLine("|cffffd040Haulwise|r", L["Click: add to shopping list  ·  Shift-click: search AH"], 1, 1, 1, 0.6, 0.6, 0.6)
        for _, rg in ipairs(r.reagents) do
            local unit, where = GP:BuyCost(rg[1])
            t:AddDoubleLine(string.format("  |T%s:14|t %s x%g", GP.ItemIcon(rg[1]), itemName(rg[1]), rg[2]),
                unit and (Coins(unit * rg[2]) .. grey(" " .. where)) or L["|cffff9944no price|r"])
        end
        t:AddDoubleLine(L["Sells for (after AH cut)"], Coins(r.sell), 0.7, 0.7, 0.7)
        t:AddDoubleLine(L["Profit"], Coins(r.profit), 0.7, 0.7, 0.7)
        if r.profitDay then
            t:AddLine(string.format(L["About %s sell a day: up to %s a day if you sold them all. Other sellers share those buyers."],
                r.perDay >= 1 and tostring(math.floor(r.perDay + 0.5)) or "<1", Coins(r.profitDay)), 0.6, 0.6, 0.6, true)
        end
        if r.listed then t:AddDoubleLine(L["On the AH now"], tostring(r.listed), 0.7, 0.7, 0.7) end
        if #r.missing > 0 then t:AddLine(L["Visit a vendor or scan the AH to price the missing reagents."], 1, 0.6, 0.3, true) end
    end,
    pickers = { profPicker() },
    actions = {
        trainerAction(),
        { label = L["Queue best 5"], click = function() GP:QueueBest(5) end,
          tip = L["Put your 5 most profitable crafts in the queue, as many as sell in about 2 days. Open the profession and the queue shows beside it."] },
        shoppingAction(),
    },
}

-- Craft → Vendor flips: buy mats on the AH, craft, sell the result to a vendor.
TAB.craft_vendor = {
    cols = {
        { key = "name", title = L["Recipe"], w = 220, icon = true },
        { key = "who", title = L["Who"], w = 80 },
        { key = "vendor", title = L["Vendor pays"], w = 96, align = "RIGHT" },
        { key = "cost", title = L["Mats now"], w = 96, align = "RIGHT" },
        { key = "profit", title = L["Profit"], w = 104, align = "RIGHT", bar = true },
        { key = "mat", title = L["Main mat"], w = 150 },
        { key = "below", title = L["Buy below"], w = 90, align = "RIGHT" },
        { key = "matNow", title = L["Now"], w = 80, align = "RIGHT" },
    },
    keepFor = 10,
    rows = function() return byProf(GP:VendorFlipRows()) end,
    bar = function(r) return math.max(0, r.profit) end,
    cells = function(r)
        local name = (r.outQty > 1 and string.format("%s x%g", itemName(r.out), r.outQty) or itemName(r.out))
        local good = r.profit > 0
        return {
            name = name, icon = GP.ItemIcon(r.out), who = grey(r.who),
            vendor = Coins(r.vendor, true), cost = Coins(r.cost, true),
            profit = good and ("|cff5fd35f+|r" .. Coins(r.profit, true)) or grey("-" .. Coins(-r.profit, true)),
            mat = r.mat and (itemName(r.mat) .. grey(" x" .. r.matQty)) or grey(L["vendor mats"]),
            below = r.below and r.below > 0 and Coins(r.below, true) or grey("–"),
            matNow = r.matNow and ((r.matNow < (r.below or 0)) and ("|cff5fd35f" .. Coins(r.matNow, true) .. "|r") or Coins(r.matNow, true)) or grey("–"),
        }
    end,
    hero = function(rows)
        local n, best = 0, nil
        for _, r in ipairs(rows) do
            if r.profit > 0 then n = n + 1; if not best or r.profit > best.profit then best = r end end
        end
        if not best then
            return grey(L["No vendor flip pays right now. Buy below shows the most each main mat can cost: watch for cheap listings."])
        end
        return string.format(L["%s pay now  ·  best: |cffffffff%s|r  |cff5fd35f+%s|r each"], plural(n, "flip"), itemName(best.out), Coins(best.profit, true))
    end,
    empty = L["No vendor flips found.\n\nOpen your profession windows once and scan the AH: Haulwise compares what a vendor pays for each craft with what its mats cost, for you and your alts."],
    click = function(r)
        if r.mat and IsShiftKeyDown and IsShiftKeyDown() then GP:SearchAH(r.mat) else GP:AddToShopping(r.key, 1) end
    end,
    tooltip = function(t, r)
        t:SetItemByID(r.out)
        t:AddLine(" ")
        t:AddDoubleLine("|cffffd040Haulwise|r", L["Click: add to shopping list  ·  Shift-click: search the main mat"], 1, 1, 1, 0.6, 0.6, 0.6)
        for _, rg in ipairs(r.reagents) do
            local unit, where = GP:BuyCost(rg[1])
            t:AddDoubleLine(string.format("  |T%s:14|t %s x%g", GP.ItemIcon(rg[1]), itemName(rg[1]), rg[2]),
                unit and (Coins(unit * rg[2]) .. grey(" " .. where)) or L["|cffff9944no price|r"])
        end
        t:AddDoubleLine(L["A vendor pays"], Coins(r.vendor), 0.7, 0.7, 0.7)
        t:AddDoubleLine(L["Profit"], Coins(r.profit), 0.7, 0.7, 0.7)
        if r.mat and r.below and r.below > 0 then
            t:AddLine(" ")
            t:AddLine(string.format(L["Pays as long as %s costs less than %s each (now %s)."], itemName(r.mat), Coins(r.below), Coins(r.matNow)), 1, 1, 1, true)
            if r.listed then t:AddLine(string.format(L["%d listed at your last scan. Only the cheapest ones may be under the limit."], r.listed), 0.6, 0.6, 0.6, true) end
        end
        t:AddLine(L["A vendor always buys: no AH cut, no waiting. Crafted from your own mats counts at what they'd cost you."], 0.6, 0.6, 0.6, true)
    end,
    pickers = { profPicker() },
    actions = { shoppingAction() },
}
TAB.craft_vendor.sort = {
    name = function(r) return itemName(r.out) end, who = function(r) return r.who end, vendor = function(r) return r.vendor end,
    cost = function(r) return r.cost end, profit = function(r) return r.profit end, mat = function(r) return r.mat and itemName(r.mat) or "" end,
    below = function(r) return r.below end, matNow = function(r) return r.matNow end,
}

local MIN_STEPS = { 1000, 2000, 5000, 10000, 50000 }
TAB.deals = {
    keepFor = 10,
    cols = {
        { key = "name", title = L["Item"], w = 236, icon = true },
        { key = "kind", title = L["Deal"], w = 104 },
        { key = "units", title = L["Units"], w = 50, align = "RIGHT" },
        { key = "buy", title = L["Buy at"], w = 96, align = "RIGHT" },
        { key = "target", title = L["Worth"], w = 96, align = "RIGHT" },
        { key = "profit", title = L["Profit"], w = 112, align = "RIGHT", bar = true },
        { key = "roi", title = "ROI", w = 60, align = "RIGHT" },
        { key = "basis", title = L["Sells in"], w = 96 },
    },
    rows = function()
        local rows, show = GP:Deals(), S().dealsShow
        if not show then return rows end
        local out = {}
        for _, r in ipairs(rows) do
            local kind = (r.kind == "under" and r.isRecipe) and "recipe" or r.kind
            if kind == show then out[#out + 1] = r end
        end
        return out
    end,
    bar = function(r) return r.profit end,
    cells = function(r)
        return {
            name = itemName(r.id), icon = GP.ItemIcon(r.id),
            kind = (r.kind == "flip" and L["|cff5fd35fVendor flip|r"]) or (r.kind == "de" and L["|cffc48cffDisenchant|r"])
                or (r.kind == "craft" and L["|cff88ccffCraft + vendor|r"]) or (r.vendorSafe and L["|cff5fd35fBelow vendor|r"])
                or (r.isRecipe and L["|cffcc88ffCheap recipe|r"] or L["Below market"]),
            units = tostring(r.units), buy = Coins(r.buy, true), target = Coins(r.target, true),
            profit = Coins(r.profit, true), roi = pct(r.roi),
            basis = (r.kind == "flip" and grey(L["a vendor, now"])) or (r.kind == "de" and grey(L["disenchant"]))
                or (r.kind == "craft" and grey(L["craft, vendor"]))
                or (r.sellDays and (r.sellDays < 1 and L["|cff5fd35f< 1 day|r"] or string.format(L["~%d days"], math.ceil(r.sellDays))))
                or grey(L["unknown"]),
        }
    end,
    hero = function(rows)
        if #rows == 0 then return L["No deals right now.  "] .. grey(L["Scan the AH to find them."]) end
        local sum = 0
        for _, r in ipairs(rows) do sum = sum + r.profit end
        local days = 0
        for _ in pairs(GP.db.scanDays or {}) do days = days + 1 end
        local note = days < 3 and grey(string.format(L["Click a row to search the AH.  Rare items show up after 3 days of scans (%d so far)."], days))
            or grey(L["Click a row to search the AH."])
        return string.format(L["%s worth |cff5fd35f%s|r in total.  %s"], plural(#rows, "deal"), Coins(sum, true), note)
    end,
    empty = L["No deals right now.\n\nScan the auction house (button at the bottom). Deals are listings 30%+ below what an item usually sells for, items listed for less than a vendor pays, gear for less than its disenchant mats, and mats cheap enough to craft into something a vendor buys for more.\n\nThe usual price of rare items (recipes, single listings) needs 3 days of scans (or TSM), so those show up from day 3."],
    click = function(r) GP:SearchAH(r.id) end,
    tooltip = function(t, r)
        t:SetItemByID(r.id)
        t:AddLine(" ")
        t:AddLine(L["|cffffd040Haulwise|r  Cheapest listings:"])
        for i, l in ipairs(GP:Cheapest(r.id)) do t:AddDoubleLine("  " .. l.c .. " x", Coins(l.u)) end
        local market, days = GP:MarketValue(r.id)
        if market then t:AddDoubleLine(L["Usual price"], Coins(market) .. grey(days >= 3 and (" (" .. days .. L[" days)"]) or L[" (this scan)"])) end
        local v = GP:VendorSell(r.id)
        if v > 0 then t:AddDoubleLine(L["Vendor pays"], Coins(v)) end
        if r.vendorSafe then t:AddLine(L["No risk: a vendor pays more than these cost, even if they don't resell."], 0.4, 0.9, 0.4, true) end
        if r.kind == "de" then
            t:AddLine(string.format(L["Disenchanting one gives about %s in mats at your prices. Haulwise counts it at 90%% of that for bad luck."], Coins(r.target)), 0.77, 0.55, 1, true)
        elseif r.kind == "craft" then
            t:AddLine(string.format(L["Craft %s and sell it to a vendor: it pays as long as this mat costs under %s each."], itemName(r.craft), Coins(r.target)), 0.53, 0.8, 1, true)
        elseif r.kind == "under" then
            if r.from == "TSM" then t:AddLine(L["Usual price from TSM: what it sells for in your region, or its market value if lower."], 0.6, 0.6, 0.6, true)
            elseif not r.days or r.days < 3 then t:AddLine(L["Based on one scan only: check the price yourself before buying."], 1, 0.6, 0.3, true) end
            local speed = GP:SellSpeedText(r.id)
            if speed then t:AddLine(speed) end
        end
    end,
    pickers = {
        {
            label = function()
                local NAMES = { under = L["Below market"], flip = L["Vendor flips"], de = L["Disenchant"], craft = L["Craft + vendor"], recipe = L["Cheap recipes"] }
                return L["Show: "] .. (NAMES[S().dealsShow] or L["All deals"])
            end,
            items = function()
                local cur = S().dealsShow
                return {
                    { text = L["All deals"], value = false, checked = cur == nil },
                    { text = L["Below market"], value = "under", checked = cur == "under", tip = L["30%+ under what it usually sells for: buy and resell."] },
                    { text = L["Vendor flips"], value = "flip", checked = cur == "flip", tip = L["Listed for less than a vendor pays: buy and sell to a vendor."] },
                    { text = L["Disenchant"], value = "de", checked = cur == "de", tip = L["Gear for less than its disenchant mats, when you or an alt can disenchant it."] },
                    { text = L["Craft + vendor"], value = "craft", checked = cur == "craft", tip = L["Mats cheap enough to craft into something a vendor buys for more (Craft > Vendor flips)."] },
                    { text = L["Cheap recipes"], value = "recipe", checked = cur == "recipe", tip = L["Recipes and patterns under what they usually sell for."] },
                }
            end,
            pick = function(v) S().dealsShow = v or nil; GP.scrollToTop = true end,
            tip = L["Every kind of deal, or one kind."],
        },
        stepsPicker(L["Min profit: "], "minProfit", MIN_STEPS, 2000, nil, L["Hide deals that make less than this."]),
    },
    options = { option(L["Include gear"], "dealsGear", L["Weapons and armor have random stats per listing, so prices jump around. Off by default."]) },
}

TAB.recipes = {
    cols = {
        { key = "name", title = L["Recipe"], w = 240, icon = true },
        { key = "prof", title = L["Profession"], w = 100 },
        { key = "skill", title = L["Skill"], w = 60, align = "RIGHT" },
        { key = "profit", title = L["Profit per craft"], w = 120, align = "RIGHT", bar = true },
        { key = "get", title = L["How to get it"], w = 290 },
        { key = "pay", title = L["Pays back"], w = 110, align = "RIGHT" },
    },
    rows = function() return byProf(GP:RecipeRowsCached()) end,
    bar = function(r) return (#(r.missing or {}) == 0 and r.profit) or 0 end,
    cells = function(r)
        local parts = {}
        for i, src in ipairs(r.sources or {}) do
            if i > 2 then parts[#parts + 1] = grey("+" .. (#r.sources - 2) .. L[" more"]); break end
            parts[#parts + 1] = GP.SourceShort(src)
        end
        if #parts == 0 and r.buyPrice then parts[1] = L["|cff88ccffAH|r "] .. Coins(r.buyPrice, true) end
        local get = #parts > 0 and table.concat(parts, grey("  ·  ")) or grey(L["not seen yet: visit trainers and vendors"])
        local pay
        if r.payback then pay = (r.payback <= 5 and "|cff5fd35f" or "") .. plural(r.payback, "craft") .. "|r"
        elseif r.kind == "ahonly" then pay = grey(L["open profession"]) end
        return {
            name = r.name or "?", icon = (r.out and GP.ItemIcon(r.out)) or r.icon or (r.itemID and GP.ItemIcon(r.itemID)) or 134939,
            prof = grey(r.prof and L[r.prof] or ""),
            skill = r.skill and ((not r.myRank and "|cffffffff") or (r.skill <= r.myRank and "|cff5fd35f")
                or (r.skill <= r.myRank + 30 and "|cffffd040") or "|cffff6b5b") .. (r.skillExact and "" or "~") .. r.skill .. "|r" or grey("?"),
            profit = (r.service and grey(L["an enchant"])) or (r.noSale and grey(L["no AH price"])) or ((r.profit and #(r.missing or {}) == 0) and Coins(r.profit, true)) or grey(L["unknown"]),
            get = get, pay = pay or grey("–"),
        }
    end,
    hero = function(rows)
        -- The quickest payback, whatever the sort; one that takes hundreds of crafts isn't a tip.
        local best
        for _, r in ipairs(rows) do
            if r.payback and r.payback <= 100 and (not best or r.payback < best.payback) then best = r end
        end
        if best then
            return string.format(L["Worth learning:  |cffffffff%s|r   pays for itself after |cff5fd35f%s|r"], best.name, plural(best.payback, "craft"))
        end
        if #rows == 0 then return nil end
        return string.format(L["%s you don't know yet.  %s"], plural(#rows, "recipe"),
            grey(L["Visit trainers and vendors to see where to get them, and scan the AH to see what they earn."]))
    end,
    empty = L["No recipes to suggest yet.\n\nOpen your profession windows once and scan the AH. Recipes you don't know yet are ranked by profit per craft and how fast they pay for themselves."],
    click = function(r)
        if IsShiftKeyDown and IsShiftKeyDown() then
            if r.itemID then GP:SearchAH(r.itemID) end
        elseif not GP:GoToRecipe(r) and r.itemID then
            GP:SearchAH(r.itemID)
        end
    end,
    tooltip = function(t, r)
        if r.out then t:SetItemByID(r.out) else t:AddLine(r.name or "?", 1, 1, 1) end
        t:AddLine(" ")
        t:AddLine(L["|cffffd040Haulwise|r: how to get it"], 1, 1, 1)
        if r.sources and #r.sources > 0 then
            for _, src in ipairs(r.sources) do
                local left, right = GP.SourceLong(src)
                t:AddDoubleLine("  " .. left, right, 0.85, 0.85, 0.85, 1, 1, 1)
            end
        else
            t:AddLine(L["  Not seen yet. Open profession trainers and vendors that sell recipes, and Haulwise remembers what they offer."], 0.6, 0.6, 0.6, true)
        end
        if r.src then t:AddLine(r.src, 0.85, 0.85, 0.85, true) end
        -- Only the wiki knows how it's learned: say how the rest gets filled in.
        local onlyWiki = r.sources and #r.sources > 0
        for _, s in ipairs(r.sources or {}) do if s.kind ~= "Wiki" then onlyWiki = false end end
        if onlyWiki then
            t:AddLine(L["Which vendor or mob isn't known yet. When you or another Haulwise player opens a vendor that sells it or loots it, it shows up here (share your data so others get it too)."], 0.6, 0.6, 0.6, true)
        end
        if r.learnCost then t:AddDoubleLine(L["Cheapest way to learn it"], Coins(r.learnCost)) end
        if r.profit then t:AddDoubleLine(L["Profit per craft"], Coins(r.profit)) end
        if r.noSale then
            if r.reagentCost and r.reagentCost > 0 then t:AddDoubleLine(L["Reagents cost"], Coins(r.reagentCost)) end
            if r.service then
                t:AddLine(L["An enchant makes no item to sell: it earns what players pay you to put it on their gear. Craft > Enchant requests shows what's asked for in trade chat."], 0.6, 0.6, 0.6, true)
            else
                t:AddLine(L["Nobody sells the result on your AH (it may bind when made), so there's no profit to show."], 0.6, 0.6, 0.6, true)
            end
        end
        if r.buyPrice then t:AddDoubleLine(L["Recipe on AH"], Coins(r.buyPrice)) end
        if r.kind == "ahonly" then t:AddLine(L["Open this profession's window so Haulwise can price what the recipe makes."], 1, 0.6, 0.3, true) end
        t:AddLine(" ")
        -- Say what a click really does (the same order as GP:GoToRecipe).
        local dest = GP:RecipeDestination(r)
        local byTrainer = (r.src and r.src:lower():find("trainer")) or r.wikiTrainer
        for _, s in ipairs(r.sources or {}) do if s.kind == "Trainer" then byTrainer = true end end
        if dest then
            t:AddLine(string.format(L["Click: waypoint to %s (%s)"], dest.name, GP.MapName(dest.map)), 0.6, 0.6, 0.6, true)
        elseif byTrainer and r.prof then
            t:AddLine(string.format(L["Click: waypoint to the nearest %s trainer"], L[r.prof]), 0.6, 0.6, 0.6, true)
        elseif r.itemID then
            t:AddLine(L["Click: search the AH for the recipe."], 0.6, 0.6, 0.6, true)
        end
        t:AddLine(L["Shift-click: search the AH"], 0.6, 0.6, 0.6)
    end,
    pickers = { profPicker() },
    options = { option(L["Show recipes far above my skill"], "recipesShowAll", L["Recipes that need 30+ more skill than you have are hidden. Skill comes from trainers, the recipe's tooltip, or (with ~) a guess from the level the crafted gear needs."]) },
}

local TIP_COLOR = { ["Sell now"] = "|cff5fd35f", ["Farm now"] = "|cff5fd35f", ["Craft now"] = "|cff5fd35f", ["Stock up"] = "|cff5fd35f",
                    ["Buy"] = "|cff5fd35f", ["Hold"] = "|cffffd060", ["Buy later"] = "|cffffd060", ["Steady"] = "|cff8a8880", ["Vendor it"] = "|cff8a8880" }
local TIP_HELP = {
    ["Sell now"] = L["It's dearer than usual and it sells: a good moment to sell what you have."],
    ["Farm now"] = L["You farm this and it's dearer than usual: a good time to farm it."],
    ["Craft now"] = L["You craft this and it's dearer than usual: craft and sell now."],
    ["Stock up"] = L["A reagent you use, cheaper than usual: buy what you'll need."],
    ["Buy"] = L["Much cheaper than usual and it sells: worth buying to resell (see Deals for how many)."],
    ["Hold"] = L["You have some, but it's cheaper than usual: wait for the price to come back."],
    ["Buy later"] = L["A reagent you use, dearer than usual: buy it later if you can."],
    ["Steady"] = L["About its usual price."],
    ["Vendor it"] = L["A vendor pays as much as the AH: no point listing it."],
}
local function marketShow()
    local NAMES = { sell = L["To sell"], buy = L["To buy"] }
    return {
        label = function() return L["Show: "] .. (NAMES[S().marketShow] or L["Everything"]) end,
        items = function()
            local cur = S().marketShow
            return {
                { text = L["Everything"], value = false, checked = cur == nil },
                { text = L["To sell"], value = "sell", checked = cur == "sell", tip = L["Sell now, Farm now and Craft now: what's dearer than usual that you have, farm or craft."] },
                { text = L["To buy"], value = "buy", checked = cur == "buy", tip = L["Stock up and Buy: reagents and items cheaper than usual."] },
            }
        end,
        pick = function(v) S().marketShow = v or nil; GP.scrollToTop = true end,
        tip = L["Everything, only what to sell now, or only what to buy now."],
    }
end
local SELL_TIPS = { ["Sell now"] = true, ["Farm now"] = true, ["Craft now"] = true }
local BUY_TIPS = { ["Stock up"] = true, ["Buy"] = true }

TAB.market = {
    keepFor = 10,
    cols = {
        { key = "name", title = L["Item"], w = 230, icon = true },
        { key = "why", title = "", w = 110 },
        { key = "have", title = L["You have"], w = 70, align = "RIGHT" },
        { key = "now", title = L["Price now"], w = 90, align = "RIGHT" },
        { key = "usual", title = L["Usual"], w = 90, align = "RIGHT" },
        { key = "change", title = L["vs usual"], w = 100, align = "RIGHT", bar = true },
        { key = "per", title = L["Sells/day"], w = 70, align = "RIGHT" },
        { key = "tip", title = L["Tip"], w = 100 },
    },
    rows = function()
        local rows, show = GP:MarketRows(), S().marketShow
        if not show then return rows end
        local out = {}
        for _, r in ipairs(rows) do
            if (show == "sell" and SELL_TIPS[r.tip]) or (show == "buy" and BUY_TIPS[r.tip]) then out[#out + 1] = r end
        end
        return out
    end,
    bar = function(r) return r.change end,
    cells = function(r)
        return {
            name = itemName(r.id), icon = GP.ItemIcon(r.id), why = grey(r.why and L[r.why] or ""),
            have = r.have and tostring(r.have) or grey("–"),
            now = Coins(r.now, true), usual = grey(Coins(r.usual, true)),
            change = pct(r.change, true) .. (r.tsm and grey(" TSM") or ""), per = demandCell(r.id),
            tip = (TIP_COLOR[r.tip] or "") .. L[r.tip] .. "|r",
        }
    end,
    hero = function(rows)
        local nSell, gain, nBuy = 0, 0, 0
        for _, r in ipairs(rows) do
            if r.tip == "Sell now" then nSell = nSell + 1; gain = gain + math.max(0, r.gain or 0) end
            if BUY_TIPS[r.tip] then nBuy = nBuy + 1 end
        end
        local parts = {}
        if nSell > 0 then parts[#parts + 1] = string.format(L["|cff5fd35fSell now:|r %s you have, |cff5fd35f+%s|r over the usual price"], plural(nSell, "item"), Coins(gain, true)) end
        if nBuy > 0 then parts[#parts + 1] = string.format(L["|cff5fd35fBuy:|r %s cheaper than usual"], plural(nBuy, "item")) end
        if #parts > 0 then return table.concat(parts, grey("   ·   ")) end
        local p, need = GP:WeekdayPattern()
        if p and p.flat then return grey(L["No clear weekday pattern on your AH: prices are about the same every day."]) end
        if p then
            return string.format(L["Your AH is cheapest on |cffffffff%s|r and dearest on |cffffffff%s|r (%.0f%% apart): buy on %s, sell on %s."],
                p.cheapest, p.dearest, p.spread * 100, p.cheapest, p.dearest)
        end
        return grey(L["Nothing stands out: what you have, farm, craft and use is about its usual price."])
    end,
    empty = function()
        local left, oldest = GP:TrendDaysLeft()
        if not oldest and not TSM_API then
            return L["No prices yet: open the auction house and press Scan AH to start."]
        end
        return L["Nothing to show yet: the usual price comes from a week of your scans, or from TSM if it's installed. Keep scanning."]
    end,
    pickers = { marketShow() },
    click = function(r) GP:SearchAH(r.id) end,
    tooltip = function(t, r)
        t:SetItemByID(r.id)
        t:AddLine(" ")
        t:AddDoubleLine(L["Price now"], Coins(r.now), 0.7, 0.7, 0.7, 1, 1, 1)
        t:AddDoubleLine(L["Usual"], Coins(r.usual), 0.7, 0.7, 0.7, 1, 1, 1)
        if r.have then t:AddDoubleLine(string.format(L["Your %d, sold now (after the AH cut)"], r.have), Coins(r.worth or 0), 0.7, 0.7, 0.7, 1, 1, 1) end
        local speed = GP:SellSpeedText(r.id)
        if speed then t:AddLine(speed) end
        t:AddLine(" ")
        t:AddLine((TIP_COLOR[r.tip] or "") .. L[r.tip] .. "|r: " .. (TIP_HELP[r.tip] or ""), 1, 1, 1, true)
        if r.tsm then
            t:AddLine(L["From TSM: its lowest listing and 60-day price for your realm. Your own scans take over once they cover a week."], 0.6, 0.6, 0.6, true)
        end
        t:AddLine(" ")
        t:AddLine(L["|cffffd040Haulwise|r price history:"])
        local h = GP:History(r.id)
        for i = math.max(1, #h - 9), #h do
            local e = h[i]
            t:AddDoubleLine("  " .. date("%a %d %b", e.d * 86400 + 43200), Coins(e.p) .. grey("  " .. e.q .. L[" listed"]))
        end
    end,
}

-- Market → Your sales: what sold and what it earned, from the mail invoices (Sales.lua).
local function when(t)
    local d = GP.Day() - GP.Day(t)
    if d <= 0 then return L["today"] elseif d == 1 then return L["yesterday"] end
    return string.format(L["%d days ago"], d)
end
TAB.market_sales = {
    cols = {
        { key = "name", title = L["Item"], w = 250, icon = true },
        { key = "count", title = L["Sold"], w = 60, align = "RIGHT" },
        { key = "each", title = L["Each"], w = 100, align = "RIGHT" },
        { key = "earned", title = L["Earned"], w = 120, align = "RIGHT", bar = true },
        { key = "last", title = L["Last sold"], w = 100, align = "RIGHT" },
        { key = "who", title = L["By"], w = 130 },
    },
    rows = function() return GP:SalesRows(30) end,
    bar = function(r) return r.earned end,
    cells = function(r)
        return {
            name = r.id and itemName(r.id) or (r.name or "?"), icon = r.id and GP.ItemIcon(r.id) or 134400,
            count = tostring(r.count), each = Coins(r.each, true), earned = Coins(r.earned, true),
            last = grey(when(r.last)), who = grey(r.who),
        }
    end,
    hero = function()
        local today = GP:SalesTotal(0)
        local week, wn = GP:SalesTotal(6)
        local month = GP:SalesTotal(29)
        return string.format(L["Earned today |cff5fd35f%s|r   ·   last 7 days |cff5fd35f%s|r (%s)   ·   30 days %s"],
            Coins(today, true), Coins(week, true), plural(wn, "item"), Coins(month, true))
    end,
    empty = L["No sales logged yet.\n\nWhen an auction sells, the gold comes by mail. Open a mailbox and Haulwise logs every sale from the invoices: what sold, for how much after the AH cut, and when."],
    click = function(r) if r.id then GP:SearchAH(r.id) end end,
    tooltip = function(t, r)
        if r.id then t:SetItemByID(r.id) else t:AddLine(r.name or "?") end
        t:AddLine(" ")
        t:AddLine(L["|cffffd040Haulwise|r  your sales (after the AH cut):"])
        for i, s in ipairs(r.sales) do
            if i > 10 then t:AddLine(grey(string.format(L["  and %d more"], #r.sales - 10))); break end
            t:AddDoubleLine("  " .. date("%a %d %b", s.t) .. grey("  " .. (s.ch or "")), math.max(1, s.c or 1) .. " x  " .. Coins(s.g))
        end
    end,
}

TAB.bags = {
    cols = {
        { key = "name", title = L["Item (cheapest first)"], w = 260, icon = true },
        { key = "count", title = L["Count"], w = 54, align = "RIGHT" },
        { key = "unit", title = L["Each"], w = 96, align = "RIGHT" },
        { key = "total", title = L["Worth"], w = 112, align = "RIGHT", bar = true },
        { key = "src", title = L["From"], w = 52, align = "CENTER" },
        { key = "status", title = L["Best move"], w = 210 },
    },
    rows = function()
        -- One row per item: stacks of the same item (and the same bound state) are added up. The
        -- row acts on its smallest stack, the one to sell or throw away first.
        local rows, byKey = {}, {}
        for _, r in ipairs(GP:BagItems()) do
            -- Gear doesn't stack and each piece can differ ("of the Owl"): those stay one per row.
            local stackable = (r.info and r.info.maxStack or 1) > 1
            local key = stackable and (r.id .. (r.bound and "b" or "")) or (r.bag .. ":" .. r.slot)
            local g = byKey[key]
            if not g then
                byKey[key] = r
                rows[#rows + 1] = r
            else
                if r.count < g.count then g.bag, g.slot = r.bag, r.slot end
                g.count, g.total = g.count + r.count, g.total + r.total
                g.stacks = (g.stacks or 1) + 1
            end
        end
        table.sort(rows, function(a, b)
            if (a.protect ~= nil) ~= (b.protect ~= nil) then return a.protect == nil end
            if a.total ~= b.total then return a.total < b.total end
            return a.id < b.id
        end)
        return rows
    end,
    bar = function(r) return r.total end,
    cells = function(r)
        local status
        if r.protect then
            status = (r.protect == "kept" and L["|cff88ccffkept (shift-click to release)|r"]) or (L["|cff8a8880protected: "] .. L[r.protect] .. "|r")
        else
            status = GP:BagAdvice(r) .. grey(L["  ·  can go"])
        end
        return {
            name = itemName(r.id), icon = GP.ItemIcon(r.id), count = r.count > 1 and tostring(r.count) or "",
            unit = Coins(r.unit, true), total = Coins(r.total, true), src = GP.SourceTag(r.src, r.d), status = status,
        }
    end,
    hero = function(rows)
        local free, total = GP:FreeSlots(), GP:TotalSlots()
        local t = GP:Totals()
        return string.format(L["%s%d|r/%d free   ·   gold %s + bags %s %s = |cffffffffTotal %s|r   %s"],
            free == 0 and "|cffff6b5b" or "|cff5fd35f", free, total, Coins(t.gold, true), Coins(t.best, true),
            grey(L["(AH "] .. Coins(t.bySrc.AH or 0, true) .. L[", DE "] .. Coins(t.bySrc.DE or 0, true) .. L[", vendor "] .. Coins(t.bySrc.V or 0, true) .. ")"),
            Coins(t.total, true), "")
    end,
    empty = L["Your bags are empty."],
    click = function(r)
        if IsShiftKeyDown and IsShiftKeyDown() then
            if GP.db.keep[r.id] then GP.db.keep[r.id] = nil else GP.db.keep[r.id] = true end
            GP:RefreshUI()
            if GP.RefreshHUD then GP:RefreshHUD() end
        end
    end,
    tooltip = function(t, r)
        t:SetHyperlink(r.link)
        GP.AddValueLines(t, r.unit, r.src, r.d, r.count)
        if r.protect then t:AddLine(L["Never offered for deletion: "] .. L[r.protect], 0.53, 0.8, 1, true) end
        t:AddLine(L["Shift-click: "] .. (GP.db.keep[r.id] and L["stop keeping it"] or L["always keep it"]), 0.6, 0.6, 0.6)
    end,
    options = {
        option(L["Disenchant value"], "useDisenchant", L["Value green, blue and purple gear at what disenchanting it gives, when you or one of your characters can disenchant it."]),
        option(L["Disenchant for mats"], "deForMats", L["Level Enchanting: gear you can disenchant yourself is marked to disenchant (and gets the Disenchant button) even when selling pays more. Off: always the move that makes the most gold."]),
        option(L["Protect reagents"], "protectReagents", L["Never offer items your known recipes use. (Crafting materials, dust, essences, shards, cloth, leather, ore, herbs, gems and recipes are never offered at all.)"]),
    },
    actions = { { label = L["Make room"], click = function() GP:ShowMakeRoom() end,
                  tip = L["Pick the cheapest items to throw away or sell, to free bag slots."] } },
}

TAB.gear = {
    cols = {
        { key = "name", title = L["Item in your bags"], w = 250, icon = true },
        { key = "who", title = L["For"], w = 110 },
        { key = "slot", title = L["Slot"], w = 90 },
        { key = "gain", title = L["Better by"], w = 100, align = "RIGHT", bar = true },
        { key = "replaces", title = L["Replaces"], w = 230 },
        { key = "lvl", title = "", w = 90 },
    },
    rows = function()
        local rows = {}
        for _, r in ipairs(GP.upgrades.mine) do r.forMe = true; rows[#rows + 1] = r end
        for _, r in ipairs(GP.upgrades.alts) do r.forMe = false; rows[#rows + 1] = r end
        return rows
    end,
    bar = function(r) return math.min(r.gain or 0, 2) end,
    cells = function(r)
        local rep = r.replaces and itemName(tonumber(r.replaces:match("item:(%d+)"))) or grey(L["empty slot"])
        return {
            name = (GP.ItemInfo(r.id) and itemName(r.id)) or (r.name and ("|cff1eff00" .. r.name .. "|r")) or itemName(r.id),
            icon = GP.ItemIcon(r.id),
            who = r.forMe and L["|cff5fd35fYou|r"] or ("|cffff9944" .. (r.alt or "?") .. "|r"),
            slot = grey(r.slotName or ""),
            gain = r.replaces and string.format("|cff5fd35f+%.0f%%|r", (r.gain or 0) * 100) or L["|cff5fd35fnew|r"],
            replaces = rep, lvl = r.atLevel and (L["|cffff9944at level "] .. r.atLevel .. "|r") or "",
        }
    end,
    hero = function(rows)
        local mine, alts = #GP.upgrades.mine, #GP.upgrades.alts
        if mine + alts == 0 then return L["No upgrades in your bags.  "] .. grey(L["New gear is checked as you loot it."]) end
        return string.format(L["|cff5fd35f%s|r for you, |cffff9944%d|r for your alts.  %s"], plural(mine, "upgrade"), alts,
            grey(L["Click: equip (you) or attach to mail (alts, at a mailbox)."]))
    end,
    empty = L["No upgrades in your bags.\n\nHaulwise checks every piece of gear you pick up with stat weights for your talent tree, and also for your other characters (log in on each once so Haulwise knows their gear)."],
    click = function(r)
        if r.forMe then GP:Equip(r)
        elseif MailFrame and MailFrame:IsShown() and GP.AttachToMail then GP.AttachToMail(r)
        else GP.Print(L["Open a mailbox to send this to "] .. (r.alt or L["your alt"]) .. ".") end
    end,
    tooltip = function(t, r)
        t:SetHyperlink(r.link)
        t:AddLine(" ")
        t:AddLine(string.format(L["|cffffd040Haulwise|r: %s +%.0f%%"], r.forMe and L["upgrade for you"] or (L["upgrade for "] .. (r.alt or "?")),
            (r.gain or 0) * 100), 1, 1, 1)
        t:AddLine(L["Weights: "] .. (r.label or "?"), 0.6, 0.6, 0.6)
        for i, d in ipairs(GP.StatDiff(r.link, r.replaces)) do
            if i > 8 then break end
            local delta = d[3] - d[2]
            t:AddDoubleLine("  " .. d[1], string.format("%s > %s  %s%+d|r", d[2], d[3], delta >= 0 and "|cff5fd35f" or "|cffff6b5b", delta),
                0.75, 0.75, 0.75, 1, 1, 1)
        end
    end,
    pickers = { weightsPicker() },
}

local holdChar, holdLoc
local function charPicker()
    return {
        label = function()
            return L["Character: "] .. (holdChar and (GP.db.chars[holdChar] and GP.db.chars[holdChar].short or holdChar) or L["All"])
        end,
        items = function()
            local keys = {}
            local realm = GP.RealmName()
            for key, c in pairs(GP.db.chars) do if c.short and c.realm == realm then keys[#keys + 1] = key end end
            table.sort(keys)
            local out = { { text = L["All characters"], value = false, checked = holdChar == nil } }
            for _, k in ipairs(keys) do out[#out + 1] = { text = GP.db.chars[k].short, value = k, checked = holdChar == k } end
            return out
        end,
        pick = function(v) holdChar = v or nil; GP.scrollToTop = true end,
        tip = L["Show one character, or all of them (same realm and faction)."],
    }
end
local LOCATIONS = { "bags", "bank", "equipped", "mail", "ah" }
local function locPicker()
    return {
        label = function() return L["Where: "] .. (holdLoc and L[GP.LOCATION_LABEL[holdLoc]] or L["All"]) end,
        items = function()
            local out = { { text = L["All places (not worn)"], value = false, checked = holdLoc == nil } }
            for _, loc in ipairs(LOCATIONS) do
                out[#out + 1] = { text = L[GP.LOCATION_LABEL[loc]], value = loc, checked = holdLoc == loc }
            end
            return out
        end,
        pick = function(v) holdLoc = v or nil; GP.scrollToTop = true end,
        tip = L["Show items in one place: bags, bank, worn, mail or on the auction house. All places leaves out the gear you wear."],
    }
end
TAB.holdings = {
    cols = {
        { key = "name", title = L["Item"], w = 260, icon = true },
        { key = "count", title = L["Count"], w = 60, align = "RIGHT" },
        { key = "where", title = L["Where"], w = 400 },
        { key = "value", title = L["Worth"], w = 112, align = "RIGHT", bar = true },
    },
    rows = function() return (GP:HoldingsRows(holdChar, holdLoc)) end,
    bar = function(r) return r.value end,
    cells = function(r)
        local parts = {}
        for i, w in ipairs(r.where) do
            if i > 4 then parts[#parts + 1] = "…"; break end
            local cc = RAID_CLASS_COLORS and w.classFile and RAID_CLASS_COLORS[w.classFile]
            local who = cc and cc.colorStr and ("|c" .. cc.colorStr .. w.char .. "|r") or ("|cffffffff" .. w.char .. "|r")
            parts[#parts + 1] = string.format("%s %s %s", who, grey("· " .. L[GP.LOCATION_LABEL[w.loc]]), w.n)
        end
        return { name = itemName(r.id), icon = GP.ItemIcon(r.id), count = tostring(r.count), where = table.concat(parts, grey("   |   ")),
                 value = r.worn and grey("worn") or Coins(r.value, true) }
    end,
    hero = function()
        local _, items = GP:HoldingsRows(holdChar, holdLoc)
        local gold, mail = GP:HoldingsGold()
        return string.format(L["Gold %s   ·   items worth %s %s   ·   gold in mail %s"],
            Coins(gold, true), Coins(items, true), grey(holdLoc == "equipped" and "" or L["(gear you wear: Where > Equipped)"]), Coins(mail, true))
    end,
    empty = L["Nothing here yet.\n\nLog in on each character once. Bank, mail and auctions are read when you open them."],
    click = function(r) GP:SearchAH(r.id) end,
    tooltip = function(t, r)
        t:SetItemByID(r.id)
        t:AddLine(" ")
        for _, w in ipairs(r.where) do t:AddDoubleLine("  " .. w.char .. "  " .. L[GP.LOCATION_LABEL[w.loc]], tostring(w.n), 0.8, 0.8, 0.8, 1, 1, 1) end
        t:AddDoubleLine(L["Worth"], r.worn and L["worn, not for sale"] or Coins(r.value))
        if not r.worn and r.sellable < r.count then t:AddLine(L["Only the ones you don't wear are counted."], 0.6, 0.6, 0.6) end
    end,
    pickers = { charPicker(), locPicker() },
}

-- Gear → On the AH: upgrades for sale, from the last full scan.
local AH_MAX_STEPS = { 0, 10000, 50000, 100000, 250000, 500000, 1000000 }
TAB.gear_ah = {
    cols = {
        { key = "name", title = L["For sale on the AH"], w = 250, icon = true },
        { key = "who", title = L["For"], w = 100 },
        { key = "slot", title = L["Slot"], w = 80 },
        { key = "gain", title = L["Better by"], w = 90, align = "RIGHT", bar = true },
        { key = "price", title = L["Price"], w = 100, align = "RIGHT" },
        { key = "value", title = L["Replaces"], w = 170 },
    },
    rows = function() return GP:AHUpgradeRows() end,
    bar = function(r) return math.min(r.gain or 0, 2) end,
    cells = function(r)
        return {
            name = itemName(r.id), icon = GP.ItemIcon(r.id),
            who = r.forMe and L["|cff5fd35fYou|r"] or ("|cffff9944" .. (r.alt or "?") .. "|r"),
            slot = grey(r.slotName or ""), gain = string.format("|cff5fd35f+%.0f%%|r", (r.gain or 0) * 100),
            price = Coins(r.price, true),
            value = (r.atLevel and (L["|cffff9944at level "] .. r.atLevel .. "|r  ") or "")
                .. (r.replaces and grey(GP.ItemInfo(tonumber(r.replaces:match("item:(%d+)")) or 0) or r.replacesName or "?") or L["|cff88ccffempty slot|r"]),
        }
    end,
    hero = function(rows)
        local d = GP.db.ahUpgrades
        if not d then return L["No AH scan with gear yet.  "] .. grey(L["Open the auction house and press Scan AH."]) end
        local b = rows[1]
        if not b then return L["No gear upgrades for sale"] .. ((S().ahUpgradeMax or 0) > 0 and L[" under your max price."] or ".") .. "  " .. grey(L["Scanned "] .. ago(time() - d.t) .. ".") end
        return string.format(L["Best buy:  %s for %s  |cff5fd35f+%.0f%%|r for %s   %s"], itemName(b.id),
            b.forMe and "you" or ("|cffff9944" .. (b.alt or "?") .. "|r"), b.gain * 100, Coins(b.price, true),
            grey(L["·  scanned "] .. ago(time() - d.t) .. L["  ·  click a row to buy it"]))
    end,
    empty = function()
        local text = L["No gear upgrades found on the auction house.\n\nOpen the auction house and press Scan AH. Haulwise checks every piece of gear for sale against what you and your alts wear (log in on each alt once), and ranks them by how much upgrade each gold buys."]
        local d = GP.db.ahUpgrades
        if d and d.listings and d.listings > 0 then
            text = text .. "\n\n" .. string.format(L["Last scan: checked %d of %d gear listings."], d.checked or 0, d.listings)
            if (d.unloaded or 0) > 0 then
                text = text .. " " .. string.format(L["The game didn't send the stats of %d: scan again later and more get checked."], d.unloaded)
            end
        end
        return text
    end,
    -- At the AH: find this exact listing (same suffix) and open the confirm box. Elsewhere: search.
    click = function(r)
        if GP.ahOpen then
            GP:ShopBuy({ id = r.id, buy = 1, link = r.link, usual = r.price, auto = true, onBought = function()
                -- Bought: off the list (from now on it's in your bags, where the Upgrade Advisor sees it).
                local d = GP.db.ahUpgrades
                for i = #(d and d.rows or {}), 1, -1 do if d.rows[i].link == r.link then table.remove(d.rows, i) end end
                GP:RefreshUI()
            end })
        else
            GP:SearchAH(r.id)
            GP.Print(L["Open the auction house, then click it again to buy it."])
        end
    end,
    tooltip = function(t, r)
        t:SetHyperlink(r.link)
        t:AddLine(" ")
        t:AddLine(string.format(L["|cffffd040Haulwise|r: %s +%.0f%% for %s"], r.forMe and L["upgrade for you"] or (L["upgrade for "] .. (r.alt or "?")),
            (r.gain or 0) * 100, Coins(r.price, true)), 1, 1, 1)
        t:AddLine(L["Weights: "] .. (r.label or "?"), 0.6, 0.6, 0.6)
        for i, d in ipairs(GP.StatDiff(r.link, r.replaces)) do
            if i > 8 then break end
            local delta = d[3] - d[2]
            t:AddDoubleLine("  " .. d[1], string.format("%s > %s  %s%+d|r", d[2], d[3], delta >= 0 and "|cff5fd35f" or "|cffff6b5b", delta),
                0.75, 0.75, 0.75, 1, 1, 1)
        end
        t:AddLine(L["Click at the AH: finds this exact listing and asks you to confirm the price. Nothing is bought without your click."], 0.6, 0.6, 0.6, true)
    end,
    pickers = { weightsPicker(), stepsPicker(L["Max price: "], "ahUpgradeMax", AH_MAX_STEPS, 0, L["any"], L["Hide listings above this price."]) },
}

-- Craft → Skill up: the cheapest recipes to raise your profession right now.
TAB.craft_skill = {
    cols = {
        { key = "name", title = L["Recipe"], w = 230, icon = true },
        { key = "prof", title = L["Profession"], w = 104 },
        { key = "color", title = L["Colour"], w = 70 },
        { key = "chance", title = L["Skill-up"], w = 70, align = "RIGHT" },
        { key = "cost", title = L["Reagents"], w = 96, align = "RIGHT" },
        { key = "back", title = L["Sell result"], w = 96, align = "RIGHT" },
        { key = "point", title = L["Per point"], w = 110, align = "RIGHT", bar = true },
    },
    rows = function() return byProf(GP:SkillRows()) end,
    bar = function(r) return r.perPoint and -r.perPoint or 0 end,
    cells = function(r)
        local col = ({ [0] = L["|cffff8040orange|r"], [1] = L["|cffffff00yellow|r"], [2] = L["|cff40c040green|r"] })[r.d] or grey("?")
        return {
            name = r.service and (r.name or "?") or itemName(r.out), icon = r.service and (r.icon or 136244) or GP.ItemIcon(r.out),
            prof = grey(r.prof and L[r.prof] or ""), color = col,
            chance = grey(string.format("~%.0f%%", r.chance * 100)),
            cost = r.priced and Coins(r.cost, true) or L["|cffff9944no price|r"],
            back = r.service and grey(L["an enchant"]) or Coins(r.back, true),
            point = r.perPoint and (r.perPoint <= 0 and L["|cff5fd35fprofit|r"] or Coins(r.perPoint, true)) or "|cffff9944?|r",
        }
    end,
    hero = function(rows)
        local b
        for _, r in ipairs(rows) do if r.perPoint then b = r; break end end
        local profs = {}
        for name, p in pairs(GP:MyProfessions()) do
            if p.rank and p.max and GP.RECIPE_SUBCLASS[name] then
                profs[#profs + 1] = string.format("%s %d/%d%s", L[name], p.rank, p.max, p.rank >= p.max and L[" |cffff9944(train!)|r"] or "")
            end
        end
        table.sort(profs)
        local tail = #profs > 0 and grey("   ·   " .. table.concat(profs, "  ·  ")) or ""
        if not b then return grey(L["Open your profession windows to see which recipes still give skill."]) .. tail end
        return string.format(L["Cheapest skill-up:  %s   %s per point%s"], b.service and b.name or itemName(b.out),
            b.perPoint <= 0 and L["|cff5fd35fearns gold|r"] or Coins(b.perPoint, true), tail)
    end,
    empty = L["No recipes that still give skill.\n\nOpen your profession windows: recipe colours (orange, yellow, green) are read from there. Grey recipes no longer give skill, so they're left out. If everything is grey, visit your trainer."],
    click = function(r)
        if IsShiftKeyDown and IsShiftKeyDown() then if r.out then GP:SearchAH(r.out) end else GP:AddToShopping(r.key, 1) end
    end,
    tooltip = function(t, r)
        t:AddLine(r.name or "?", GOLD[1], GOLD[2], GOLD[3])
        t:AddLine(L["Chances are estimates: orange always gives a point, yellow usually, green rarely. The colour is from the last time you opened the profession window."], 0.8, 0.8, 0.8, true)
        t:AddLine(" ")
        t:AddDoubleLine(L["Reagents"], r.priced and Coins(r.cost) or L["no price"], 0.7, 0.7, 0.7, 1, 1, 1)
        t:AddDoubleLine(L["You get back by selling the result"], Coins(r.back), 0.7, 0.7, 0.7, 1, 1, 1)
        if r.perPoint then t:AddDoubleLine(L["Cost per skill point"], Coins(r.perPoint), 0.7, 0.7, 0.7, 1, 1, 1) end
        t:AddLine(" ")
        t:AddLine(L["Click: add to your shopping list.  Shift-click: search the result on the AH."], 0.6, 0.6, 0.6, true)
    end,
    pickers = { profPicker() },
    actions = { trainerAction(), shoppingAction() },
}

-- Craft → Enchant requests: what people ask enchanters for in trade chat. An estimate.
-- Where to learn an enchant you don't know: the lowest-skill rank chat could mean. Kept on the row.
local function enchantLearn(r)
    if r.known or r.vague or not r.names or #r.names == 0 then return nil end
    if r.learn ~= nil then return r.learn or nil end
    local best, bestSkill
    for _, n in ipairs(r.names) do
        local w = GP.WikiRecipe(n)
        local sk = w and w.skill or 999
        if not bestSkill or sk < bestSkill then best, bestSkill = n, sk end
    end
    local name = best:gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end)
    local srcs, _, itemID, _, trainer = GP:LearnSources(name)
    r.learn = { name = name, sources = srcs, itemID = itemID, wikiTrainer = trainer, prof = "Enchanting" }
    return r.learn
end

TAB.craft_enchants = {
    cols = {
        { key = "name", title = L["Enchant asked for"], w = 250, icon = true },
        { key = "n", title = L["Asked (7 d)"], w = 80, align = "RIGHT" },
        { key = "perHour", title = L["~ per hour"], w = 80, align = "RIGHT" },
        { key = "offer", title = L["~ offered"], w = 90, align = "RIGHT" },
        { key = "gold", title = L["~ gold/hour"], w = 110, align = "RIGHT", bar = true },
        { key = "skill", title = L["Skill"], w = 56, align = "RIGHT" },
        { key = "known", title = L["Learn it"], w = 220 },
    },
    rows = function() return (GP:EnchantRowsCached()) end,
    bar = function(r) return r.perHourGold or 0 end,
    cells = function(r)
        return {
            name = r.vague and grey(r.label) or r.label, icon = "Interface\\Icons\\Trade_Engraving",
            n = tostring(r.n),
            perHour = r.perHour and grey("~") .. string.format(r.perHour < 10 and "%.1f" or "%.0f", r.perHour) or grey("–"),
            offer = r.offer and grey("~") .. Coins(r.offer, true) or grey(L["not said"]),
            gold = r.perHourGold and grey("~") .. Coins(r.perHourGold, true) or grey("–"),
            skill = r.skill and tostring(r.skill) or grey("–"),
            known = r.vague and grey("–") or (r.known and "|cff5fd35f" .. L["you know it"] .. "|r")
                or (enchantLearn(r) and enchantLearn(r).sources[1] and GP.SourceShort(enchantLearn(r).sources[1])) or grey(L["not known where"]),
        }
    end,
    hero = function(rows)
        local _, info = GP:EnchantRowsCached()
        if not GP.db.settings.hearTrade then return grey(L["Not listening to trade chat. Press Start listening to count requests."]) end
        if info.hours < 0.25 then
            return grey(L["Estimate from trade chat: listening. Spend some time in a city with trade chat, and requests show up here."])
        end
        return string.format(L["|cffffd040Estimate|r from trade chat:  %s asked for in %.1f hours of trade (7 days)  ·  %s advertising"],
            plural(info.total, "enchant"), info.hours, plural(info.supply, "enchanter"))
    end,
    empty = L["No enchant requests heard yet.\n\nWhile you're in a city, Haulwise counts the messages in trade chat that ask for an enchanter, per enchant, and how long you've listened. After a few hours you'll see what people want and what they offer for it.\n\nIt's an estimate: many ask by whisper, others answer first, and the words in chat are guessed at. Nothing about who asked is saved."],
    -- A click sets a waypoint to where you learn it (a vendor that sells it, or your trainer).
    click = function(r)
        local learn = not r.known and enchantLearn(r)
        if learn and not GP:GoToRecipe(learn) then GP.Print(L["No place known for it yet: see the tooltip."]) end
    end,
    tooltip = function(t, r)
        t:AddLine(r.label, GOLD[1], GOLD[2], GOLD[3])
        local learn = not r.known and not r.vague and enchantLearn(r)
        if learn then
            t:AddLine(" ")
            t:AddLine(string.format(L["Where to learn %s:"], learn.name), 0.8, 0.8, 0.8)
            for i, src in ipairs(learn.sources) do
                if i > 5 then break end
                local left, right = GP.SourceLong(src)
                t:AddDoubleLine("  " .. left, right, 1, 1, 1, 0.7, 0.7, 0.7)
            end
            if #learn.sources == 0 then t:AddLine("  " .. L["Not known yet. Recipes other players share fill this in."], 0.6, 0.6, 0.6, true) end
            if GP:RecipeDestination(learn) or learn.wikiTrainer then t:AddLine(L["Click for a waypoint."], 0.4, 0.8, 1) end
            t:AddLine(" ")
        end
        t:AddDoubleLine(L["Asked for, last 7 days"], tostring(r.n), 0.7, 0.7, 0.7, 1, 1, 1)
        if r.perHour then t:AddDoubleLine(L["Per hour you were in trade chat"], string.format("~%.1f", r.perHour), 0.7, 0.7, 0.7, 1, 1, 1) end
        if r.offer then
            t:AddDoubleLine(L["Gold offered in chat (middle)"], Coins(r.offer) .. grey(" (" .. plural(#r.offers, "offer") .. ")"), 0.7, 0.7, 0.7, 1, 1, 1)
        else
            t:AddLine(L["Nobody named a price: most pay a tip, and you're usually given the mats."], 0.7, 0.7, 0.7, true)
        end
        if #(r.names or {}) > 0 then
            t:AddLine(" ")
            t:AddLine(L["Counts any of these (chat rarely says which rank):"], 0.8, 0.8, 0.8)
            local known = {}
            for _, c in pairs(GP.db.chars or {}) do for n in pairs(c.enchants or {}) do known[n] = true end end
            for _, n in ipairs(r.names) do
                local name = n:gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end)
                t:AddLine("  " .. (known[n] and "|cff5fd35f" or "|cffaaaaaa") .. name .. "|r")
            end
        end
        t:AddLine(" ")
        t:AddLine(L["An estimate from trade chat, not sales: use it to see what people want."], 1, 0.6, 0.3, true)
    end,
    heroAction = function()
        if S().hearTrade then return L["Stop listening"], function() S().hearTrade = false end end
        return L["Start listening"], function() S().hearTrade = true end
    end,
}

-- Farm → By zone: where to go, not just which mob.
TAB.farm_zones = {
    keepFor = 3,
    cols = {
        { key = "name", title = L["Zone"], w = 190 },
        { key = "lvl", title = L["Lvl"], w = 60, align = "CENTER" },
        { key = "mobs", title = L["Mobs"], w = 56, align = "RIGHT" },
        { key = "kills", title = L["Kills"], w = 60, align = "RIGHT" },
        { key = "best", title = L["Best mob"], w = 200 },
        { key = "est", title = L["Gold/h"], w = 110, align = "RIGHT", bar = true },
        { key = "safe", title = L["Safe/h"], w = 96, align = "RIGHT" },
    },
    rows = function() return GP:ZoneRows() end,
    bar = function(r) return r.est end,
    cells = function(r)
        local lv = r.minL and (r.minL == r.maxL and tostring(r.minL) or (r.minL .. "-" .. r.maxL)) or "?"
        return {
            name = (r.here and "|cff5fd35f" or "|cffffffff") .. GP.ZoneName(r.zone) .. "|r" .. (r.here and grey(L["  (you're here)"]) or ""),
            lvl = lv, mobs = tostring(r.mobs), kills = confColor(r.kills) .. r.kills .. "|r",
            best = r.bestName, est = Coins(r.est, true), safe = grey(Coins(r.safe, true)),
        }
    end,
    hero = function(rows)
        local b = rows[1]
        if not b then return nil end
        local here
        for _, r in ipairs(rows) do if r.here then here = r end end
        -- Same figure the zones are ranked by (Rank button), so the best zone is the top row.
        local key = S().sortBy == "est" and "est" or "safe"
        local tail = (here and here ~= b) and grey(string.format(L["   ·   here in %s: %s/h"], here.zone, Coins(here[key], true))) or ""
        local fmt = key == "safe" and L["Best zone:  |cffffffff%s|r   %s/h safe on %s%s"] or L["Best zone:  |cffffffff%s|r   %s/h on %s%s"]
        return string.format(fmt, GP.ZoneName(b.zone), Coins(b[key], true), b.bestName, tail)
    end,
    empty = L["No kills recorded yet.\n\nGo farm and loot what you kill. Zones are ranked by the best gold per hour you can make there."],
    click = function(r)
        S().farmZone = r.zone
        S().views.farm = nil
        GP.scrollToTop = true
        GP:RefreshUI()
    end,
    tooltip = function(t, r)
        t:AddLine(GP.ZoneName(r.zone), GOLD[1], GOLD[2], GOLD[3])
        for i, m in ipairs(r.list) do
            if i > 8 then break end
            t:AddDoubleLine(m.name, Coins(m.est, true) .. "/h", 1, 1, 1, 1, 1, 1)
        end
        t:AddLine(" ")
        t:AddLine(L["Click: show only this zone's mobs."], 0.6, 0.6, 0.6)
    end,
    pickers = { rankPicker(), showPicker() },
    options = {
        option(L["Hide mobs above my level"], "levelWindow", L["Hide mobs more than 2 levels above you, and mobs nobody has killed yet that are more than 10 levels below you."]),
        option(L["Community data"], "useShared", L["Add everyone's pooled kills (shipped with the addon) and friends' imports to your own."]),
    },
}

-- Farm → Sessions: your saved farm runs, newest first.
local function sessionActions()
    return {
        { label = function() return GP.SessionPaused() and L["Resume"] or L["Pause"] end,
          click = function() GP:ToggleSessionPause() end,
          tip = L["While paused, the clock stops and loot stays out of this session (it still counts for drop rates)."] },
        { label = L["New session"], click = function()
            if GP:StartNewSession() then GP.Print(L["Session saved. A new one has started."]) end
          end, tip = L["Save this session (when it's 3 minutes or more) and start a new one."] },
    }
end
TAB.farm_sessions = {
    cols = {
        { key = "t", title = L["When"], w = 110, icon = true },
        { key = "where", title = L["Where"], w = 170 },
        { key = "char", title = L["Who"], w = 90 },
        { key = "secs", title = L["Time"], w = 70, align = "RIGHT" },
        { key = "earned", title = L["Earned"], w = 110, align = "RIGHT" },
        { key = "perHour", title = L["Gold/h"], w = 120, align = "RIGHT", bar = true },
        { key = "kills", title = L["Kills"], w = 60, align = "RIGHT" },
        { key = "best", title = L["Most killed"], w = 170 },
    },
    rows = function() return GP:SessionRows() end,
    bar = function(r) return r.perHour end,
    cells = function(r)
        local m = r.best and GP:MergedMobs()[r.best]
        local h, mm = math.floor(r.secs / 3600), math.floor(r.secs % 3600 / 60)
        return {
            t = date("%d %b  %H:%M", r.t), icon = r.rec.inst and "Interface\\Icons\\INV_Misc_Key_03" or "Interface\\Icons\\INV_Misc_Map_01",
            where = r.where, char = grey(r.char),
            secs = h > 0 and string.format("%d:%02d", h, mm) or string.format(L["%d min"], mm),
            earned = Coins(r.earned, true), perHour = Coins(r.perHour, true), kills = tostring(r.kills),
            best = r.best and ((m and m.name) or (L["NPC #"] .. r.best)) .. grey(" x" .. r.rec.mobs[1][2]) or grey("–"),
        }
    end,
    hero = function(rows)
        local _, perHour, mins = GP.SessionEarned()
        local now = string.format(L["This session: %s/h for %d min"], Coins(perHour, true), mins)
        if GP.SessionPaused() then now = now .. "  |cffff9944" .. L["(paused)"] .. "|r" end
        if #rows == 0 then return now end
        local best = rows[1]
        for _, r in ipairs(rows) do if r.perHour > best.perHour then best = r end end
        return now .. grey("   ·   ") .. string.format(L["best saved: |cffffffff%s|r/h in %s"], Coins(best.perHour, true), best.where)
    end,
    empty = L["No saved sessions yet.\n\nA session is saved when you start a new one (click the session box at the top, or New session here), when you leave a dungeon, or when you come back after 30 minutes away. Sessions under 3 minutes aren't saved."],
    click = function(r) GP:ShowSessionLoot(r.rec) end,
    tooltip = function(t, r)
        t:AddLine(r.where .. grey("  " .. date("%d %b %H:%M", r.t)), GOLD[1], GOLD[2], GOLD[3])
        t:AddDoubleLine(L["Loot (worth)"], Coins(r.rec.value or 0), 0.7, 0.7, 0.7, 1, 1, 1)
        if (r.rec.sales or 0) > 0 then t:AddDoubleLine(L["AH sales collected"], Coins(r.rec.sales), 0.7, 0.7, 0.7, 1, 1, 1) end
        if r.rec.mobs and #r.rec.mobs > 0 then
            t:AddLine(" ")
            t:AddLine(L["Most killed"], 0.8, 0.8, 0.8)
            local merged = GP:MergedMobs()
            for _, e in ipairs(r.rec.mobs) do
                local m = merged[e[1]]
                t:AddDoubleLine("  " .. ((m and m.name) or (L["NPC #"] .. e[1])), "x" .. e[2], 1, 1, 1, 0.8, 0.8, 0.8)
            end
        end
        if r.rec.items and #r.rec.items > 0 then
            t:AddLine(" ")
            t:AddLine(L["Best loot"], 0.8, 0.8, 0.8)
            for i, e in ipairs(r.rec.items) do
                if i > 5 then break end
                t:AddDoubleLine("  " .. (GP.ItemInfo(e[1]) or ("#" .. e[1])), "x" .. e[2], 1, 1, 1, 0.8, 0.8, 0.8)
            end
        end
        local src = GP:SessionSources(r.rec)
        if src then t:AddLine(" "); t:AddLine(src, 0.8, 0.8, 0.8, true) end
        t:AddLine(" ")
        t:AddLine(L["Click: what it gave, item by item. Right-click to delete this session."], 0.6, 0.6, 0.6, true)
    end,
    rightClick = function(r) GP:DeleteSession(r.i) end,
    actions = sessionActions(),
}
TAB.farm_sessions.sort = {
    t = function(r) return r.t end, where = function(r) return r.where end, char = function(r) return r.char end,
    secs = function(r) return r.secs end, earned = function(r) return r.earned end, perHour = function(r) return r.perHour end,
    kills = function(r) return r.kills end, best = function(r) return r.best or 0 end,
}

-- Sorting by column ---------------------------------------------------------------------------
-- Each tab says how to get a sortable value per column. Missing values always go last.
local function nm(id) return ((GP.ItemInfo(id)) or ""):lower() end
local function topEarner(r) return r.lines[1] and nm(r.lines[1].id) or "" end

TAB.farm.sort = {
    name = function(r) return r.name:lower() end, zone = function(r) return GP.ZoneName(r.zone):lower() end,
    lvl = function(r) return r.minL end, kills = function(r) return r.kills end, kph = function(r) return r.kph end,
    perKill = function(r) return r.perKill end, est = function(r) return r.est end, safe = function(r) return r.safe end,
    top = topEarner,
}
TAB.bags.sort = {
    name = function(r) return nm(r.id) end, count = function(r) return r.count end, unit = function(r) return r.unit end,
    total = function(r) return r.total end, src = function(r) return r.src end, status = function(r) return r.protect or "" end,
}
TAB.gear.sort = {
    name = function(r) return nm(r.id) end, who = function(r) return r.forMe and "" or (r.alt or ""):lower() end,
    slot = function(r) return r.slotName end, gain = function(r) return r.gain end,
    replaces = function(r) return r.replaces and nm(tonumber(r.replaces:match("item:(%d+)"))) or "" end,
    lvl = function(r) return r.atLevel end,
}
TAB.gear_ah.sort = {
    name = function(r) return nm(r.id) end, who = function(r) return r.forMe and "" or (r.alt or ""):lower() end,
    slot = function(r) return r.slotName end, gain = function(r) return r.gain end, price = function(r) return r.price end,
    value = function(r) return r.replaces and (GP.ItemInfo(tonumber(r.replaces:match("item:(%d+)")) or 0) or ""):lower() or "" end,
}
TAB.craft_skill.sort = {
    name = function(r) return nm(r.out) end, prof = function(r) return r.prof end, color = function(r) return r.d end,
    chance = function(r) return r.chance end, cost = function(r) return r.priced and r.cost or nil end,
    back = function(r) return r.back end, point = function(r) return r.perPoint end,
}
TAB.craft_enchants.sort = {
    name = function(r) return r.label:lower() end, n = function(r) return r.n end, perHour = function(r) return r.perHour end,
    offer = function(r) return r.offer end, gold = function(r) return r.perHourGold end, skill = function(r) return r.skill end,
    known = function(r) return r.known and 1 or 0 end,
}
TAB.market.sort = {
    name = function(r) return itemName(r.id) end, why = function(r) return r.why or "" end, have = function(r) return r.have end,
    now = function(r) return r.now end, usual = function(r) return r.usual end, change = function(r) return r.change end,
    per = function(r) return r.per end, tip = function(r) return r.tip end,
}
TAB.farm_zones.sort = {
    name = function(r) return GP.ZoneName(r.zone):lower() end, lvl = function(r) return r.minL end, mobs = function(r) return r.mobs end,
    kills = function(r) return r.kills end, best = function(r) return r.bestName:lower() end,
    est = function(r) return r.est end, safe = function(r) return r.safe end,
}
local function priced(r) return #(r.missing or {}) == 0 end
TAB.craft.sort = {
    name = function(r) return nm(r.out) end, prof = function(r) return r.prof end,
    cost = function(r) return priced(r) and r.cost or nil end, sell = function(r) return r.sell end,
    profit = function(r) return priced(r) and r.profit or nil end, margin = function(r) return priced(r) and r.margin or nil end,
    demand = function(r) return (GP:SellSpeed(r.out)) end, trend = function(r) return r.trend end,
    perDay = function(r) return r.profitDay end,
}
TAB.deals.sort = {
    name = function(r) return nm(r.id) end, kind = function(r) return r.kind end, units = function(r) return r.units end,
    buy = function(r) return r.buy end, target = function(r) return r.target end, profit = function(r) return r.profit end,
    roi = function(r) return r.roi end, basis = function(r) return r.sellDays or (r.kind ~= "under" and 0) or 999 end,
}
TAB.recipes.sort = {
    name = function(r) return (r.name or ""):lower() end, prof = function(r) return r.prof end,
    skill = function(r) return r.skill end,
    profit = function(r) return priced(r) and r.profit or nil end, get = function(r) return r.learnCost end,
    pay = function(r) return r.payback end,
}
TAB.market_sales.sort = {
    name = function(r) return (r.id and nm(r.id)) or (r.name or ""):lower() end, count = function(r) return r.count end,
    each = function(r) return r.each end, earned = function(r) return r.earned end,
    last = function(r) return r.last end, who = function(r) return r.who:lower() end,
}
TAB.holdings.sort = {
    name = function(r) return nm(r.id) end, count = function(r) return r.count end,
    where = function(r) return #r.where end, value = function(r) return r.worn and -1 or r.value end,
}

function GP:SortBy(key)
    local s = self.db.settings
    s.sorts = s.sorts or {}
    local tab = current()
    local cur = s.sorts[tab]
    if cur and cur.key == key then
        cur.desc = not cur.desc
    else
        -- Numbers start biggest first, words start at A.
        local t = TAB[tab]
        if not (t.sort and t.sort[key]) then return end -- this view has no such column
        local sample
        for _, r in ipairs(t.rows()) do sample = t.sort[key](r); if sample ~= nil then break end end
        s.sorts[tab] = { key = key, desc = type(sample) == "number" }
    end
    self.scrollToTop = true
    self:RefreshUI()
end

function GP:ApplySort(t, rows)
    local cur = self.db.settings.sorts and self.db.settings.sorts[current()]
    if not (cur and t.sort and t.sort[cur.key]) then return end
    local get = t.sort[cur.key]
    local keyed = {}
    for i, r in ipairs(rows) do
        local v = get(r)
        if type(v) == "boolean" then v = v and 1 or 0 end
        keyed[i] = { r = r, v = v, i = i }
    end
    table.sort(keyed, function(a, b)
        if a.v == nil or b.v == nil then
            if (a.v == nil) ~= (b.v == nil) then return b.v == nil end
            return a.i < b.i
        end
        if type(a.v) ~= type(b.v) then a.v, b.v = tostring(a.v), tostring(b.v) end
        if a.v ~= b.v then
            if cur.desc then return a.v > b.v else return a.v < b.v end
        end
        return a.i < b.i
    end)
    for i, k in ipairs(keyed) do rows[i] = k.r end
end

-- Window -------------------------------------------------------------------------------------

local f, rows, offset, data = nil, {}, 0, {}
-- Five main tabs: what used to be tabs of their own are views of them now.
TAB.ah, TAB.ah_prices, TAB.ah_sales = TAB.deals, TAB.market, TAB.market_sales
TAB.craft_recipes, TAB.bags_holdings = TAB.recipes, TAB.holdings
TAB.deals, TAB.market, TAB.market_sales, TAB.recipes, TAB.holdings = nil, nil, nil, nil, nil

local tabButtons, toggleBar = {}, {}
local cachedRows
local updateDisenchant -- defined below RefreshUI's helpers


local function makeRow(parent, i)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(ROW_H)
    row:SetPoint("TOPLEFT", 12, -(176 + (i - 1) * ROW_H))
    row:SetPoint("RIGHT", -16, 0)
    if i % 2 == 0 then tex(row, "BACKGROUND", C.zebra):SetAllPoints() end
    row.hoverBg = tex(row, "BACKGROUND", C.hover)
    row.hoverBg:SetAllPoints()
    row.hoverBg:Hide()
    row.bar = tex(row, "BORDER", C.bar)
    row.bar:SetHeight(ROW_H - 6)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(18, 18)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.cells = {}
    for c = 1, 9 do
        local fs = row:CreateFontString(nil, "OVERLAY", "HaulwiseFontSmall")
        fs:SetWordWrap(false)
        row.cells[c] = fs
    end
    row:SetScript("OnEnter", function(self)
        self.hoverBg:Show()
        local t = TAB[current()]
        if self.data and t.tooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            t.tooltip(GameTooltip, self.data)
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function(self) self.hoverBg:Hide(); GameTooltip:Hide() end)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function(self, button)
        local t = TAB[current()]
        if not self.data then return end
        if button == "RightButton" then
            if t.rightClick then t.rightClick(self.data); GP:RefreshUI() end
            return
        end
        if t.click then t.click(self.data) end
    end)
    return row
end

local function layoutColumns()
    local t = TAB[current()]
    local x = 4
    -- Columns stretch with the window: every column grows (or shrinks) by the same factor.
    local sum = 0
    for _, col in ipairs(t.cols) do sum = sum + col.w end
    local factor = math.max(0.6, ((f:GetWidth() or W) - 44) / sum)
    for _, col in ipairs(t.cols) do col.ww = math.floor(col.w * factor) end
    for c = 1, #f.headers do f.headers[c]:Hide(); f.headerBtns[c]:Hide() end
    local sort = S().sorts and S().sorts[current()]
    for i, col in ipairs(t.cols) do
        local h = f.headers[i]
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", f, "TOPLEFT", 12 + x + (col.icon and 24 or 0), -158)
        h:SetWidth(col.ww - 8 - (col.icon and 24 or 0))
        h:SetJustifyH(col.align or "LEFT")
        local title = L[col.title]
        if sort and sort.key == col.key then
            title = title .. (sort.desc and " |TInterface\\Buttons\\Arrow-Down-Up:10:10:0:-2|t" or " |TInterface\\Buttons\\Arrow-Up-Up:10:10:0:2|t")
            h:SetTextColor(1, 0.9, 0.5)
        else
            h:SetTextColor(0.85, 0.7, 0.35)
        end
        h:SetText(title)
        h:Show()
        local b = f.headerBtns[i]
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", f, "TOPLEFT", 12 + x, -155)
        b:SetWidth(col.ww - 4)
        b.key = (t.sort and t.sort[col.key]) and col.key or nil
        b:SetShown(b.key ~= nil)
        col.x = x
        x = x + col.ww
    end
    for _, row in ipairs(rows) do
        row.barCol = nil
        for c = 1, 9 do
            local fs, col = row.cells[c], t.cols[c]
            fs:ClearAllPoints()
            if col then
                local pad = col.icon and 24 or 0
                fs:SetPoint("LEFT", row, "LEFT", col.x + pad, 0)
                fs:SetWidth(col.ww - 8 - pad)
                fs:SetJustifyH(col.align or "LEFT")
                fs:Show()
                if col.icon then row.icon:ClearAllPoints(); row.icon:SetPoint("LEFT", row, "LEFT", col.x, 0) end
                if col.bar then row.barCol = col end
            else
                fs:Hide()
            end
        end
    end
end

local function build()
    f = CreateFrame("Frame", "HaulwiseFrame", UIParent, "BackdropTemplate")
    f:SetSize(W, H)
    f:SetPoint("CENTER")
    f:SetFrameStrata("HIGH")
    f:SetBackdrop(FLAT)
    f:SetBackdropColor(0.055, 0.058, 0.07, GP.db.settings.opacity or 0.96)
    table.insert(GP.panels, f)
    f:SetBackdropBorderColor(unpack(C.border))
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        GP.db.positions.HaulwiseFrame = { p, rp, x, y }
    end)
    -- Not in UISpecialFrames: Escape doesn't close it. It stays until you press X.
    f:Hide()

    -- Header strip
    local head = tex(f, "BACKGROUND", C.header)
    head:SetPoint("TOPLEFT", 1, -1)
    head:SetPoint("TOPRIGHT", -1, -1)
    head:SetHeight(56)
    local headLine = tex(f, "BORDER", { 0.5, 0.4, 0.18, 0.6 })
    headLine:SetPoint("TOPLEFT", head, "BOTTOMLEFT")
    headLine:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT")
    headLine:SetHeight(1)

    local logo = f:CreateTexture(nil, "ARTWORK")
    logo:SetSize(36, 36)
    logo:SetPoint("TOPLEFT", 12, -10)
    logo:SetTexture("Interface\\AddOns\\Haulwise\\Media\\icon")
    local title = f:CreateFontString(nil, "OVERLAY", "HaulwiseFontLarge")
    title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 10, -1)
    title:SetText("Haulwise")
    title:SetTextColor(unpack(GOLD))
    f.who = f:CreateFontString(nil, "OVERLAY", "HaulwiseFontSmall")
    f.who:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
    f.who:SetTextColor(0.7, 0.68, 0.62)

    -- Session pill (right side of header)
    local pill = CreateFrame("Frame", nil, f, "BackdropTemplate")
    pill:SetSize(310, 34)
    pill:SetPoint("TOPRIGHT", -96, -11)
    pill:SetBackdrop(FLAT)
    pill:SetBackdropColor(0.13, 0.11, 0.07, 1)
    pill:SetBackdropBorderColor(0.42, 0.33, 0.15, 1)
    f.sessTop = pill:CreateFontString(nil, "OVERLAY", "HaulwiseFontGold")
    f.sessTop:SetPoint("TOPRIGHT", -10, -4)
    f.sessBottom = pill:CreateFontString(nil, "OVERLAY", "HaulwiseFontSmallGrey")
    f.sessBottom:SetPoint("BOTTOMRIGHT", -10, 4)
    local sessLabel = pill:CreateFontString(nil, "OVERLAY", "HaulwiseFontSmallGrey")
    sessLabel:SetPoint("LEFT", 10, 0)
    sessLabel:SetText(L["THIS\nSESSION"])
    sessLabel:SetJustifyH("LEFT")
    f.sessLabel = sessLabel
    pill:EnableMouse(true)
    -- Click: pause or resume, start a new session, or see the saved ones.
    pill:SetScript("OnMouseUp", function(self)
        GameTooltip:Hide()
        GP.OpenMenu(self, function()
            local paused = GP.SessionPaused()
            return {
                { text = paused and L["Resume"] or L["Pause"], click = function() GP:ToggleSessionPause() end,
                  tip = L["While paused, the clock stops and loot stays out of this session (it still counts for drop rates)."] },
                { text = L["New session"], click = function()
                    if GP:StartNewSession() then GP.Print(L["Session saved. A new one has started."]) end
                  end, tip = L["Save this session (when it's 3 minutes or more) and start a new one."] },
                { text = L["Your sessions"], click = function()
                    S().tab = "farm"; setView("farm", "sessions")
                  end, tip = L["Your saved sessions on the Farm tab."] },
            }
        end)
    end)
    pill:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GP.SessionTooltip(GameTooltip)
        GameTooltip:Show()
    end)
    pill:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 0, 0)
    close:SetScript("OnClick", function() GP.db.settings.winShown = false; f:Hide() end)
    f:HookScript("OnHide", function() updateDisenchant(false); if GP.CloseMenu then GP.CloseMenu() end end)

    -- Tabs
    local x = 12
    for _, t in ipairs(TABS) do
        local b = CreateFrame("Button", nil, f)
        b:SetSize(150, 30)
        b:SetPoint("TOPLEFT", x, -62)
        b.bg = tex(b, "BACKGROUND", { 1, 1, 1, 0.05 })
        b.bg:SetAllPoints()
        b.under = tex(b, "ARTWORK", { GOLD[1], GOLD[2], GOLD[3], 1 })
        b.under:SetPoint("BOTTOMLEFT")
        b.under:SetPoint("BOTTOMRIGHT")
        b.under:SetHeight(2)
        b.ic = b:CreateTexture(nil, "ARTWORK")
        b.ic:SetSize(16, 16)
        b.ic:SetPoint("LEFT", 10, 0)
        b.ic:SetTexture(t.icon)
        b.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.fs = b:CreateFontString(nil, "OVERLAY", "HaulwiseFontGold")
        b.fs:SetPoint("LEFT", b.ic, "RIGHT", 7, 0)
        b.fs:SetText(L[t.label])
        local hl = tex(b, "HIGHLIGHT", { 1, 0.82, 0.25, 0.08 })
        hl:SetAllPoints()
        b:SetScript("OnClick", function() GP.CloseMenu(); S().tab = t.key; offset = 0; GP:RefreshUI() end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(L[t.label], GOLD[1], GOLD[2], GOLD[3])
            GameTooltip:AddLine(L[t.tip], 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b.key = t.key
        tabButtons[#tabButtons + 1] = b
        x = x + 154
    end
    local tabLine = tex(f, "BORDER", C.line)
    tabLine:SetPoint("TOPLEFT", 12, -92)
    tabLine:SetPoint("TOPRIGHT", -12, -92)
    tabLine:SetHeight(1)

    -- Hero line: the single best thing on this tab, with a gold accent bar.
    local heroBg = tex(f, "BACKGROUND", { 1, 0.82, 0.25, 0.06 })
    heroBg:SetPoint("TOPLEFT", 12, -100)
    heroBg:SetPoint("TOPRIGHT", -12, -100)
    heroBg:SetHeight(26)
    local accent = tex(f, "ARTWORK", { GOLD[1], GOLD[2], GOLD[3], 1 })
    accent:SetPoint("TOPLEFT", heroBg, "TOPLEFT")
    accent:SetSize(3, 26)
    f.hero = f:CreateFontString(nil, "OVERLAY", "HaulwiseFontGold")
    f.hero:SetPoint("LEFT", heroBg, "LEFT", 12, 0)
    f.hero:SetPoint("RIGHT", heroBg, "RIGHT", -8, 0)
    f.hero:SetJustifyH("LEFT")
    f.hero:SetWordWrap(false)

    -- Control row: views on the left, then pickers and Options; actions on the right.
    f.toggleRow = CreateFrame("Frame", nil, f)
    f.toggleRow:SetPoint("TOPLEFT", 12, -131)
    f.toggleRow:SetPoint("TOPRIGHT", -12, -131)
    f.toggleRow:SetHeight(22)
    f.segBox = CreateFrame("Frame", nil, f.toggleRow, "BackdropTemplate")
    f.segBox:SetHeight(22)
    f.segBox:SetBackdrop(FLAT)
    f.segBox:SetBackdropColor(0.09, 0.08, 0.06, 1)
    f.segBox:SetBackdropBorderColor(0.42, 0.33, 0.15, 1)
    f.optionsBtn = flatButton(f.toggleRow, "", 100)
    f.heroBtn = flatButton(f, "", 100)
    f.heroBtn:SetHeight(20)
    f.heroBtn:SetPoint("RIGHT", heroBg, "RIGHT", -4, 0)
    f.heroBg = heroBg

    -- Column headers
    f.headers, f.headerBtns = {}, {}
    for i = 1, 9 do
        local h = f:CreateFontString(nil, "OVERLAY", "HaulwiseFontSmallGold")
        h:SetTextColor(0.85, 0.7, 0.35)
        f.headers[i] = h
        -- Click a column title to sort by it; click again to flip the order.
        local b = CreateFrame("Button", nil, f)
        b:SetHeight(18)
        local hl = tex(b, "HIGHLIGHT", { 1, 0.82, 0.25, 0.08 })
        hl:SetAllPoints()
        b:SetScript("OnClick", function(self)
            if self.key then GP:SortBy(self.key) end
        end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(L["Click to sort, click again to reverse"], 1, 1, 1)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        f.headerBtns[i] = b
    end
    local colLine = tex(f, "BORDER", C.line)
    colLine:SetPoint("TOPLEFT", 12, -173)
    colLine:SetPoint("TOPRIGHT", -12, -173)
    colLine:SetHeight(1)

    for i = 1, MAX_ROWS do rows[i] = makeRow(f, i) end

    -- Slim scroll indicator
    f.track = tex(f, "BACKGROUND", { 1, 1, 1, 0.04 })
    f.track:SetPoint("TOPRIGHT", -8, -176)
    f.track:SetSize(3, ROWS * ROW_H)
    f.thumb = tex(f, "ARTWORK", { GOLD[1], GOLD[2], GOLD[3], 0.6 })
    f.thumb:SetWidth(3)

    f.empty = f:CreateFontString(nil, "OVERLAY", "HaulwiseFont")
    f.empty:SetPoint("TOP", 0, -230)
    f.empty:SetWidth(560)
    f.empty:SetTextColor(0.65, 0.63, 0.58)
    f.empty:SetSpacing(3)

    -- Start here: three steps for a new player, over the list until they press Got it.
    f.start = CreateFrame("Frame", nil, f, "BackdropTemplate")
    f.start:SetPoint("TOP", 0, -190)
    f.start:SetSize(620, 300)
    f.start:SetBackdrop(FLAT)
    f.start:SetBackdropColor(0.07, 0.075, 0.09, 0.98)
    f.start:SetBackdropBorderColor(0.5, 0.4, 0.18, 1)
    f.start:SetFrameLevel(f:GetFrameLevel() + 20)
    f.start:EnableMouse(true)
    local st = f.start:CreateFontString(nil, "OVERLAY", "HaulwiseFontLarge")
    st:SetPoint("TOPLEFT", 20, -18)
    st:SetText(L["Start here: four steps and Haulwise knows your gold"])
    local steps = {
        { L["1.  Scan the auction house"], L["Open the AH and press Scan AH (bottom right). Now every item has a price."] },
        { L["2.  Open your professions"], L["Open each profession window once, so Craft knows your recipes. Log in on your alts once too: Gear and Bags > Holdings then cover them."] },
        { L["3.  Look in Bags"], L["See what everything you carry is worth, and the best move for each item: sell, auction, disenchant or keep."] },
        { L["4.  Go farm"], L["Kill and loot as usual. Farm ranks mobs by real gold per hour, and Share data makes everyone's numbers better."] },
    }
    local y = -52
    for _, step in ipairs(steps) do
        local h = f.start:CreateFontString(nil, "OVERLAY", "HaulwiseFontGold")
        h:SetPoint("TOPLEFT", 20, y)
        h:SetText(step[1])
        local d = f.start:CreateFontString(nil, "OVERLAY", "HaulwiseFont")
        d:SetPoint("TOPLEFT", 40, y - 18)
        d:SetWidth(560)
        d:SetJustifyH("LEFT")
        d:SetText(step[2])
        y = y - 54
    end
    local ok = flatButton(f.start, L["Got it"], 110)
    ok:SetPoint("BOTTOMRIGHT", -16, 14)
    ok:SetPrimary(true)
    ok:SetScript("OnClick", function() GP.db.startDone = true; f.start:Hide(); GP:RefreshUI() end)
    local more = flatButton(f.start, L["Open the guide"], 120)
    more:SetPoint("RIGHT", ok, "LEFT", -8, 0)
    more:SetScript("OnClick", function() if GP.ToggleGuide then GP:ToggleGuide() end end)
    GP.startCard = f.start
    -- Someone who already scanned and farmed a bit doesn't need it (/haul start brings it back).
    if not GP.db.startDone and (GP.db.priceScanTime or 0) > 0 and GP:OwnKills() >= 50 then GP.db.startDone = true end
    f.start:SetShown(not GP.db.startDone)

    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta)
        offset = math.max(0, math.min(#data - ROWS, offset - delta * 3))
        GP:DrawRows()
    end)

    -- The scroll bar can be dragged, or clicked to jump. A wider, invisible grip sits over the
    -- slim track; the thumb widens while the mouse is on it.
    local grip = CreateFrame("Frame", nil, f)
    grip:SetPoint("TOP", f.track, "TOP")
    grip:SetPoint("BOTTOM", f.track, "BOTTOM")
    grip:SetWidth(16)
    grip:SetFrameLevel(f:GetFrameLevel() + 30)
    grip:EnableMouse(true)
    f.grip = grip
    local function scrollToCursor()
        if #data <= ROWS then return end
        local _, cy = GetCursorPosition()
        cy = cy / grip:GetEffectiveScale()
        local top, h, th = f.track:GetTop(), f.track:GetHeight(), f.thumb:GetHeight()
        if not top then return end
        local frac = math.max(0, math.min(1, (top - cy - th / 2) / math.max(1, h - th)))
        local new = math.floor(frac * (#data - ROWS) + 0.5)
        if new ~= offset then offset = new; GP:DrawRows() end
    end
    local function stopDrag(self)
        self:SetScript("OnUpdate", nil)
        if not self:IsMouseOver() then f.thumb:SetWidth(3) end
    end
    grip:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        scrollToCursor()
        self:SetScript("OnUpdate", function(s)
            if not IsMouseButtonDown("LeftButton") then stopDrag(s) else scrollToCursor() end
        end)
    end)
    grip:SetScript("OnMouseUp", stopDrag)
    grip:SetScript("OnEnter", function() f.thumb:SetWidth(6) end)
    grip:SetScript("OnLeave", function(self) if not self:GetScript("OnUpdate") then f.thumb:SetWidth(3) end end)
    grip:EnableMouseWheel(true)
    grip:SetScript("OnMouseWheel", function(_, delta)
        offset = math.max(0, math.min(#data - ROWS, offset - delta * 3))
        GP:DrawRows()
    end)

    -- Footer strip
    local foot = tex(f, "BACKGROUND", C.header)
    foot:SetPoint("BOTTOMLEFT", 1, 1)
    foot:SetPoint("BOTTOMRIGHT", -1, 1)
    foot:SetHeight(40)
    local footLine = tex(f, "BORDER", { 0.5, 0.4, 0.18, 0.6 })
    footLine:SetPoint("BOTTOMLEFT", foot, "TOPLEFT")
    footLine:SetPoint("BOTTOMRIGHT", foot, "TOPRIGHT")
    footLine:SetHeight(1)
    f.footer = f:CreateFontString(nil, "OVERLAY", "HaulwiseFontSmall")
    f.footer:SetPoint("BOTTOMLEFT", 14, 22)
    f.footer:SetPoint("RIGHT", -330, 0)
    f.footer:SetJustifyH("LEFT")
    f.footer:SetWordWrap(false)
    f.footer:SetTextColor(0.65, 0.63, 0.58)
    -- Second line: how fresh the community data is, and what you haven't shared. Click to import.
    f.comm = CreateFrame("Button", nil, f)
    f.comm:SetPoint("BOTTOMLEFT", 14, 6)
    f.comm:SetPoint("RIGHT", f, "RIGHT", -330, 0)
    f.comm:SetHeight(14)
    f.comm.text = f.comm:CreateFontString(nil, "OVERLAY", "HaulwiseFontSmall")
    f.comm.text:SetAllPoints()
    f.comm.text:SetJustifyH("LEFT")
    f.comm.text:SetWordWrap(false)
    f.comm:SetScript("OnClick", function() GP:ShowImport() end)
    f.comm:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(L["Community data"], 1, 0.82, 0.25)
        local com = GP:CommunityInfo()
        if com then
            GameTooltip:AddLine(string.format(L["Drop rates, recipe sources and vendor prices pooled from %s, as of %s."],
                plural(com.contributors or 0, "player"), date("%d %b %Y", com.time or 0)), 1, 1, 1, true)
        else
            GameTooltip:AddLine(L["None loaded yet."], 1, 1, 1, true)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["The pool is rebuilt every hour. To get it now: press \"Copy community data\" on "] .. GP.SITE_URL .. L[", then click here and paste it (Ctrl+V)."], 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine(L["Haulwise gets a fresh copy every day through CurseForge too."], 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    f.comm:SetScript("OnLeave", function() GameTooltip:Hide() end)

    f.scan = flatButton(f, L["Scan AH"], 110)
    f.scan:SetPoint("BOTTOMRIGHT", -12, 9)
    f.scan:SetScript("OnClick", function() GP:ScanAH() end)
    tip(f.scan, function(t)
        local status = GP:ScanStatus()
        if status then
            t:AddLine(L["Scanning the auction house"], 1, 0.82, 0.25)
            t:AddLine(status, 1, 1, 1, true)
            return
        end
        local ok, why = GP:CanScan()
        if ok then
            t:AddLine(L["Scan every auction"], 1, 0.82, 0.25)
            t:AddLine(L["Reads all listings at once (the game allows one full scan every 15 minutes)."], 1, 1, 1, true)
        else
            t:AddLine(L["Can't scan right now"], 1, 0.82, 0.25)
            t:AddLine((why:gsub("^%l", string.upper)) .. ".", 1, 1, 1, true)
        end
    end)
    f.import = flatButton(f, L["Import"], 84)
    f.import:SetPoint("RIGHT", f.scan, "LEFT", -6, 0)
    f.import:SetScript("OnClick", function() GP:ShowImport() end)
    f.export = flatButton(f, L["Share data"], 100)
    f.export:SetPoint("RIGHT", f.import, "LEFT", -6, 0)
    f.export:SetScript("OnClick", function() GP:ShowExport() end)
    tip(f.export, function(t)
        t:AddLine(L["Share your data"], 1, 0.82, 0.25)
        t:AddLine(L["Your kills and loot, plus the trainer and vendor recipes and reagent prices you've seen. No names, no account."], 0.8, 0.8, 0.8, true)
        t:AddLine(L["Haulwise can't reach the internet, so sharing is manual: copy the text and paste it on "] .. GP.SITE_URL .. L[". The pool is rebuilt every hour: press Import and paste the community data from the same page to get it right away, or get it with the next daily update."], 1, 1, 1, true)
        local new = GP:UnsharedKills()
        if new > 0 then t:AddLine(new .. L[" kills not shared yet."], 0.37, 0.83, 0.37) end
    end)

    GP.MakeScalable(f, "winScale")
    local gear = GP.IconButton(f, "Interface\\Buttons\\UI-OptionsButton", L["Settings"], 18)
    gear:SetPoint("TOPRIGHT", f, "TOPRIGHT", -40, -19)
    gear:SetScript("OnClick", function() GP:ToggleSettings() end)
    local help = GP.IconButton(f, "Interface\\FriendsFrame\\InformationIcon", L["Guide"], 18)
    help:SetPoint("RIGHT", gear, "LEFT", -8, 0)
    help:SetScript("OnClick", function() GP:ToggleGuide() end)
    local relayoutPending
    GP.MakeResizable(f, "HaulwiseFrame", 760, 400, 1800, 1200, function()
        ROWS = math.max(4, math.min(MAX_ROWS, math.floor((f:GetHeight() - 176 - 50) / ROW_H)))
        if relayoutPending then return end
        relayoutPending = true
        C_Timer.After(0.05, function() relayoutPending = nil; GP:RefreshUI() end)
    end)
    ROWS = math.max(4, math.min(MAX_ROWS, math.floor((f:GetHeight() - 176 - 50) / ROW_H)))

    local acc = 0
    f:SetScript("OnUpdate", function(_, el)
        acc = acc + el
        if acc > 5 then acc = 0; GP:DrawSession(); GP:RefreshScanButton() end
    end)
    f:SetScript("OnShow", function() GP:RefreshUI() end)
end

function GP:DrawSession()
    if not f then return end
    local s = self.session
    local total, perHour, mins = GP.SessionEarned()
    f.sessTop:SetText(Coins(perHour, true) .. L[" |cffaaaaaa/ hour|r"])
    f.sessLabel:SetText(GP.SessionPaused() and L["|cffff9944PAUSED|r\n|cff8a8880click to resume|r"]
        or (s.instance and ("|cff8a8880" .. L["IN"] .. "|r\n" .. s.instance) or L["THIS\nSESSION"]))
    if (s.sales or 0) > 0 then
        f.sessBottom:SetText(string.format(L["loot %s + sales %s  ·  %d min"], Coins(s.value, true), Coins(s.sales, true), mins))
    else
        f.sessBottom:SetText(string.format(L["%s in %d min  ·  %d kills"], Coins(total, true), mins, s.kills))
    end
end

-- The session box's tooltip: where this session's gold came from.
function GP.SessionTooltip(t, clickHint)
    local s = GP.session
    local total, perHour, mins = GP.SessionEarned()
    t:AddLine(L["This session"], 1, 0.82, 0.25)
    t:AddDoubleLine(L["Loot (worth)"], GP.Coins(s.value or 0), 0.7, 0.7, 0.7, 1, 1, 1)
    local src = GP.SessionSources and GP:SessionSources(s)
    if src then t:AddLine("  " .. src, 0.7, 0.7, 0.7, true) end
    if s.lastDrop then
        local d = s.lastDrop
        t:AddDoubleLine(L["Last good drop"], (GP.ItemInfo(d.id) or ("#" .. d.id)) .. " x" .. d.qty .. "  " .. GP.Coins(d.value, true), 0.7, 0.7, 0.7, 1, 1, 1)
    end
    t:AddDoubleLine(string.format(L["AH sales collected (%d)"], s.salesN or 0), GP.Coins(s.sales or 0), 0.7, 0.7, 0.7, 1, 1, 1)
    t:AddDoubleLine(L["Earned"], GP.Coins(total) .. "  ·  " .. GP.Coins(perHour, true) .. L["/h"], 0.7, 0.7, 0.7, 1, 0.82, 0.25)
    if GetMoney and s.gold0 then
        local d = GetMoney() - s.gold0
        t:AddDoubleLine(L["Gold in your bags"], (d < 0 and "|cffff6b5b-" or "|cff5fd35f+") .. GP.Coins(math.abs(d)) .. "|r", 0.7, 0.7, 0.7, 1, 1, 1)
    end
    t:AddDoubleLine(L["Kills"], tostring(s.kills or 0), 0.7, 0.7, 0.7, 1, 1, 1)
    t:AddLine(string.format(L["%d min. Sales count when you open the mailbox. Gold in your bags also counts vendors, quests and what you spent."], mins), 0.6, 0.6, 0.6, true)
    t:AddLine(clickHint or L["Click: pause, start a new session, or see your saved ones."], 0.6, 0.6, 0.6, true)
end

function GP:DrawRows()
    local t = TAB[current()]
    local maxBar = 0
    for _, r in ipairs(data) do maxBar = math.max(maxBar, math.abs(t.bar and t.bar(r) or 0)) end
    for i = 1, MAX_ROWS do
        local row, r = rows[i], i <= ROWS and data[i + offset] or nil
        row.data = r
        if r then
            local cells = t.cells(r)
            for c, col in ipairs(t.cols) do row.cells[c]:SetText(cells[col.key] or "") end
            if t.cols[1].icon then
                -- A mob's real portrait, drawn by the game from its model, when there is one.
                local drawn = false
                if cells.portrait and row.portrait == cells.portrait then
                    drawn = true   -- already drawn on this row: portraits cost a render each
                elseif cells.portrait and SetPortraitTextureFromCreatureDisplayID then
                    drawn = pcall(SetPortraitTextureFromCreatureDisplayID, row.icon, cells.portrait)
                    if drawn then row.icon:SetTexCoord(0, 1, 0, 1); row.portrait = cells.portrait end
                end
                if not drawn then
                    row.portrait = nil
                    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                    row.icon:SetTexture(cells.icon or 134400)
                end
                row.icon:Show()
            else
                row.icon:Hide()
            end
            local bc = row.barCol
            local v = t.bar and t.bar(r) or 0
            if bc and maxBar > 0 and v ~= 0 then
                row.bar:ClearAllPoints()
                row.bar:SetPoint("RIGHT", row, "LEFT", bc.x + bc.ww - 4, 0)
                row.bar:SetWidth(math.max(2, (bc.ww - 8) * math.abs(v) / maxBar))
                row.bar:SetColorTexture(unpack(v < 0 and C.barNeg or C.bar))
                row.bar:Show()
            else
                row.bar:Hide()
            end
            row:Show()
        else
            row:Hide()
        end
    end
    f.track:SetHeight(ROWS * ROW_H)
    if #data > ROWS then
        local h = ROWS * ROW_H
        local th = math.max(20, h * ROWS / #data)
        f.thumb:SetHeight(th)
        f.thumb:ClearAllPoints()
        f.thumb:SetPoint("TOP", f.track, "TOP", 0, -(h - th) * offset / (#data - ROWS))
        f.thumb:Show(); f.track:Show()
        if f.grip then f.grip:Show() end
    else
        f.thumb:Hide(); f.track:Hide()
        if f.grip then f.grip:Hide() end
    end
end

-- A small menu under a button: a list to pick one from, or switches to turn on and off.
-- Items: { text, checked = true/false, radio = true, header = true, tip, click, keepOpen }.
local menu, catcher
local function closeMenu()
    if menu then menu:Hide() end
    if catcher then catcher:Hide() end
end
GP.CloseMenu = closeMenu
GP.OpenMenu = function(anchor, build) return GP._openMenu(anchor, build) end

local fillMenu
local function openMenu(anchor, build)
    if menu and menu:IsShown() and menu.anchor == anchor then closeMenu(); return end
    if not menu then
        catcher = CreateFrame("Button", nil, UIParent)
        catcher:SetAllPoints(UIParent)
        catcher:SetFrameStrata("FULLSCREEN_DIALOG")
        catcher:RegisterForClicks("AnyUp")
        catcher:SetScript("OnClick", closeMenu)
        menu = CreateFrame("Frame", "HaulwiseMenu", UIParent, "BackdropTemplate")
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:SetBackdrop(FLAT)
        menu:SetBackdropColor(0.07, 0.065, 0.05, 0.98)
        menu:SetBackdropBorderColor(0.42, 0.33, 0.15, 1)
        menu:EnableMouse(true)
        menu:SetScript("OnHide", function() catcher:Hide() end)
        menu.rows = {}
        tinsert(UISpecialFrames, "HaulwiseMenu")   -- Escape closes it
    end
    menu.anchor, menu.build = anchor, build
    catcher:SetFrameLevel(1)
    menu:SetFrameLevel(catcher:GetFrameLevel() + 10)
    local a, u = anchor:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if a and u and u > 0 then menu:SetScale(a / u) end
    catcher:Show()
    menu:Show()
    fillMenu()
end

GP._openMenu = openMenu

fillMenu = function()
    local items = menu.build()
    local w, y = 140, -6
    for i, item in ipairs(items) do
        local r = menu.rows[i]
        if not r then
            r = CreateFrame("Button", nil, menu)
            r:SetHeight(20)
            r.hl = tex(r, "HIGHLIGHT", { 1, 0.82, 0.25, 0.12 })
            r.hl:SetAllPoints()
            r.box = CreateFrame("Frame", nil, r, "BackdropTemplate")
            r.box:SetSize(12, 12)
            r.box:SetPoint("LEFT", 8, 0)
            r.box:SetBackdrop(FLAT)
            r.box:SetBackdropColor(0.1, 0.1, 0.1, 1)
            r.box:SetBackdropBorderColor(0.5, 0.42, 0.2, 1)
            r.fill = tex(r.box, "ARTWORK", { GOLD[1], GOLD[2], GOLD[3], 1 })
            r.fill:SetPoint("TOPLEFT", 3, -3)
            r.fill:SetPoint("BOTTOMRIGHT", -3, 3)
            r.fs = r:CreateFontString(nil, "OVERLAY", "HaulwiseFontSmall")
            r.fs:SetPoint("LEFT", 28, 0)
            r.fs:SetJustifyH("LEFT")
            menu.rows[i] = r
        end
        r.item = item
        r.fs:SetText(item.text)
        r.box:SetShown(not item.header)
        r.fill:SetShown(item.checked and true or false)
        if item.header then
            r.fs:SetPoint("LEFT", 8, 0)
            r.fs:SetTextColor(0.85, 0.7, 0.35)
            r.hl:SetAlpha(0)
        else
            r.fs:SetPoint("LEFT", 28, 0)
            if item.checked then r.fs:SetTextColor(1, 1, 1) else r.fs:SetTextColor(0.78, 0.76, 0.72) end
            r.hl:SetAlpha(1)
        end
        r:SetScript("OnClick", function(self)
            local it = self.item
            if it.header or not it.click then return end
            it.click()
            GP:RefreshUI()
            if it.keepOpen and menu:IsShown() then fillMenu() else closeMenu() end
        end)
        r:SetScript("OnEnter", function(self)
            if not self.item.tip then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(self.item.text, GOLD[1], GOLD[2], GOLD[3])
            GameTooltip:AddLine(self.item.tip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 4, y)
        r:SetPoint("TOPRIGHT", -4, y)
        r:Show()
        w = math.max(w, (r.fs:GetStringWidth() or 0) + 44)
        y = y - 20
    end
    for i = #items + 1, #menu.rows do menu.rows[i]:Hide() end
    menu:SetSize(math.min(w, 420), -y + 6)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", menu.anchor, "BOTTOMLEFT", 0, -2)
end

local ARROW = " |TInterface\\Buttons\\Arrow-Down-Up:10:10:0:-2|t"

-- Buttons for the control row, reused between redraws.
local ctl = { seg = {}, pick = {}, act = {} }

local function segmentButton(i)
    local b = ctl.seg[i]
    if b then return b end
    b = CreateFrame("Button", nil, f.segBox)
    b:SetHeight(20)
    b.on = tex(b, "BACKGROUND", { 1, 0.82, 0.25, 0.16 })
    b.on:SetAllPoints()
    b.line = tex(b, "ARTWORK", { GOLD[1], GOLD[2], GOLD[3], 1 })
    b.line:SetPoint("BOTTOMLEFT")
    b.line:SetPoint("BOTTOMRIGHT")
    b.line:SetHeight(2)
    b.hoverBg = tex(b, "HIGHLIGHT", { 1, 0.82, 0.25, 0.08 })
    b.hoverBg:SetAllPoints()
    b.fs = b:CreateFontString(nil, "OVERLAY", "HaulwiseFontSmall")
    b.fs:SetPoint("CENTER", 0, 0)
    ctl.seg[i] = b
    return b
end

local function controlButton(pool, i)
    local b = pool[i]
    if b then return b end
    b = flatButton(f.toggleRow, "", 100)
    b:SetHeight(22)
    pool[i] = b
    return b
end

local function fitButton(b, text)
    b:SetLabel(text)
    b:SetWidth(math.max(70, (b.label:GetStringWidth() or 60) + 24))
end

local function buildControls(t, mainTab)
    for _, b in ipairs(ctl.seg) do b:Hide() end
    for _, b in ipairs(ctl.pick) do b:Hide() end
    for _, b in ipairs(ctl.act) do b:Hide() end
    f.segBox:Hide()
    f.optionsBtn:Hide()
    local x = 0

    -- Views: which list this tab shows.
    local views = VIEWS[mainTab]
    if views then
        local cur = S().views and S().views[mainTab]
        if cur and not TAB[mainTab .. "_" .. cur] then cur = nil end
        local sx = 1
        for i, v in ipairs(views) do
            local b = segmentButton(i)
            local on = v[1] == cur
            b.fs:SetText(v[2])
            b.fs:SetTextColor(on and GOLD[1] or 0.7, on and GOLD[2] or 0.68, on and GOLD[3] or 0.62)
            b.on:SetShown(on)
            b.line:SetShown(on)
            b:SetWidth((b.fs:GetStringWidth() or 60) + 26)
            b:ClearAllPoints()
            b:SetPoint("LEFT", f.segBox, "LEFT", sx, 0)
            b:SetScript("OnClick", function() closeMenu(); setView(mainTab, v[1]); GP:RefreshUI() end)
            tip(b, function(tt) tt:AddLine(v[2], GOLD[1], GOLD[2], GOLD[3]); tt:AddLine(v[3], 1, 1, 1, true) end)
            b:Show()
            sx = sx + b:GetWidth()
        end
        f.segBox:SetWidth(sx + 1)
        f.segBox:ClearAllPoints()
        f.segBox:SetPoint("LEFT", f.toggleRow, "LEFT", 0, 0)
        f.segBox:Show()
        x = sx + 1 + 16
    end

    -- Pickers: "Profession: All" and the like, each a small menu.
    for i, spec in ipairs(t.pickers or {}) do
        local b = controlButton(ctl.pick, i)
        fitButton(b, spec.label() .. ARROW)
        b:ClearAllPoints()
        b:SetPoint("LEFT", f.toggleRow, "LEFT", x, 0)
        b:SetScript("OnClick", function(self)
            openMenu(self, function()
                local out = {}
                for _, it in ipairs(spec.items()) do
                    out[#out + 1] = { text = it.text, checked = it.checked, tip = it.tip,
                                      click = function() spec.pick(it.value) end }
                end
                return out
            end)
        end)
        tip(b, function(tt) tt:AddLine(spec.tip, 1, 1, 1, true) end)
        b:Show()
        x = x + b:GetWidth() + 8
    end

    -- Options: the switches for this list, in one menu.
    local shown = {}
    for _, spec in ipairs(t.options or {}) do
        if not spec[4] or spec[4]() then shown[#shown + 1] = spec end
    end
    if #shown > 0 then
        local b = f.optionsBtn
        fitButton(b, L["Options"] .. ARROW)
        b:ClearAllPoints()
        b:SetPoint("LEFT", f.toggleRow, "LEFT", x, 0)
        b:SetScript("OnClick", function(self)
            openMenu(self, function()
                local out = {}
                for _, spec in ipairs(shown) do
                    local key = spec[2]
                    out[#out + 1] = { text = spec[1], checked = S()[key] and true or false, tip = spec[3], keepOpen = true,
                                      click = function() S()[key] = not S()[key]; GP.scrollToTop = true end }
                end
                return out
            end)
        end)
        tip(b, function(tt)
            tt:AddLine(L["Options for this list:"], GOLD[1], GOLD[2], GOLD[3])
            for _, spec in ipairs(shown) do
                tt:AddDoubleLine("  " .. spec[1], S()[spec[2]] and L["on"] or grey(L["off"]), 0.85, 0.85, 0.85, 1, 1, 1)
            end
        end)
        b:Show()
    end

    -- Actions: on the right, the first one furthest right.
    local right, leftmost = f.toggleRow, nil
    for i, spec in ipairs(t.actions or {}) do
        local b = controlButton(ctl.act, i)
        fitButton(b, type(spec.label) == "function" and spec.label() or spec.label)
        b:ClearAllPoints()
        if i == 1 then b:SetPoint("RIGHT", f.toggleRow, "RIGHT", 0, 0)
        else b:SetPoint("RIGHT", right, "LEFT", -6, 0) end
        b:SetScript("OnClick", function() closeMenu(); spec.click(); GP:RefreshUI() end)
        tip(b, function(tt) tt:AddLine(spec.tip, 1, 1, 1, true) end)
        b:Show()
        right, leftmost = b, b
    end
    f.leftAction = leftmost

    -- The hero line's own button, for the one thing that line is about.
    local label, click
    if t.heroAction then label, click = t.heroAction() end
    if label then
        fitButton(f.heroBtn, label)
        f.heroBtn:SetScript("OnClick", function() click(); GP:RefreshUI() end)
        f.heroBtn:Show()
        f.hero:SetPoint("RIGHT", f.heroBtn, "LEFT", -8, 0)
    else
        f.heroBtn:Hide()
        f.hero:SetPoint("RIGHT", f.heroBg, "RIGHT", -8, 0)
    end
end

-- For the tests: the control row and the menu.
GP._ui = { ctl = ctl, frame = function() return f end, menu = function() return menu end }

-- Disenchant button (Bags tab). A secure button can't live inside the window (that would block
-- opening and closing it in combat), so it sits on UIParent, lined up with the window, and only
-- appears out of combat.
local deButton
local function disenchantName() return GP.DisenchantSpellName() end

function GP:DisenchantCandidate()
    local name = disenchantName()
    if not name then return nil end
    -- Where disenchanting pays most: the biggest gain first. "For mats": the one that costs the
    -- least gold compared with selling, so the Gold you'd lose stays small.
    local best, bestScore
    for _, r in ipairs(self:BagItems()) do
        if not r.protect and GP.CanDisenchantMyself(r.d) then
            local score
            if r.src == "DE" then
                score = 1e12 + r.total
            elseif GP:MatsDisenchant(r) then
                score = -(r.total - (r.d.de or 0) * (r.count or 1))
            end
            if score and (not bestScore or score > bestScore) then best, bestScore = r, score end
        end
    end
    return best, name
end

updateDisenchant = function(show)
    if InCombatLockdown and InCombatLockdown() then return end
    local cand, spell = nil, nil
    if show then cand, spell = GP:DisenchantCandidate() end
    if not cand then if deButton then deButton:Hide() end return end
    if not deButton then
        deButton = CreateFrame("Button", "HaulwiseDisenchantButton", UIParent, "SecureActionButtonTemplate,BackdropTemplate")
        deButton:SetSize(170, 22)
        deButton:SetFrameStrata("HIGH")
        deButton:SetBackdrop(FLAT)
        deButton:SetBackdropColor(0.16, 0.1, 0.2, 1)
        deButton:SetBackdropBorderColor(0.6, 0.45, 0.8, 1)
        deButton:RegisterForClicks("AnyUp", "AnyDown")
        deButton.label = deButton:CreateFontString(nil, "OVERLAY", "HaulwiseFontSmall")
        deButton.label:SetPoint("LEFT", 8, 0)
        deButton.label:SetPoint("RIGHT", -8, 0)
        deButton.label:SetWordWrap(false)
        deButton:SetAttribute("type", "macro")
        -- Right before the click: find the item the button names where it is *now*. The bag and
        -- slot were taken when the list was drawn; after a disenchant or a bag change they can
        -- point at an empty or different slot, and then the spell just waited for a target.
        deButton:SetScript("PreClick", function(self)
            if InCombatLockdown and InCombatLockdown() then return end
            local bag, slot = GP.FindInBags(self.itemID, self.link)
            if bag then
                self:SetAttribute("macrotext", string.format("/cast %s\n/use %d %d", self.spell, bag, slot))
                self.target = { bag = bag, slot = slot }
                GP.deTarget = self.target
            else
                self:SetAttribute("macrotext", "")   -- gone: do nothing rather than leave the spell waiting
                GP.deTarget = nil
                C_Timer.After(0.2, function() updateDisenchant(f and f:IsShown() and current() == "bags") end)
            end
        end)
        deButton:SetScript("PostClick", function()
            C_Timer.After(2, function() if f and f:IsShown() then updateDisenchant(current() == "bags") end end)
        end)
        deButton:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            if self.link then GameTooltip:SetHyperlink(self.link) end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L["Disenchanting this gives more than selling it. Click to disenchant."], 0.77, 0.55, 1, true)
            GameTooltip:Show()
        end)
        deButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    deButton:SetAttribute("macrotext", string.format("/cast %s\n/use %d %d", spell, cand.bag, cand.slot))
    deButton.link, deButton.itemID, deButton.spell = cand.link, cand.id, spell
    deButton.target = { bag = cand.bag, slot = cand.slot }
    deButton.label:SetText(L["|cffc48cffDisenchant|r "] .. itemName(cand.id))
    deButton:ClearAllPoints()
    if f.leftAction then deButton:SetPoint("RIGHT", f.leftAction, "LEFT", -6, 0)
    else deButton:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -131) end
    -- Above the window, or the window takes the clicks.
    deButton:SetFrameStrata(f:GetFrameStrata())
    deButton:SetFrameLevel(f:GetFrameLevel() + 50)
    deButton:Show()
end

GP:On("PLAYER_REGEN_DISABLED", function()
    if deButton then deButton:Hide(); deButton:ClearAllPoints() end
end)
GP:On("PLAYER_REGEN_ENABLED", function() if f and f:IsShown() then GP:RefreshUI() end end)

-- Lists that take tens of milliseconds to work out (Farm, Deals...) are kept for a few seconds
-- between redraws: bags, loot and kills redraw the window often. Any change of a setting, menu,
-- view, zone or AH scan works them out again at once.
local rowCache = {}
local function settingsToken()
    local parts = {}
    for k, v in pairs(S()) do if type(v) ~= "table" then parts[#parts + 1] = tostring(v) end end
    local views = S().views or {}
    parts[#parts + 1] = tostring(views[S().tab])
    parts[#parts + 1] = tostring(GP:Char().profFilter)
    parts[#parts + 1] = tostring(GP.db.priceScanTime)
    parts[#parts + 1] = tostring(GP:CurrentZone())
    return table.concat(parts, "|")
end
cachedRows = function(t, key)
    if not t.keepFor then return t.rows() end
    local token = key .. "|" .. settingsToken()
    local c = rowCache[key]
    if c and c.token == token and GetTime() - c.t < t.keepFor then return c.rows end
    local rows = t.rows()
    -- Only the list on screen is kept: the others would just hold memory.
    rowCache = { [key] = { token = token, t = GetTime(), rows = rows } }
    return rows
end
function GP:ForgetRows() rowCache = {} end

-- Is this item on the rows you can see right now? (So a name the game loads for a tooltip
-- doesn't redraw the whole list.)
function GP.ListShows(id)
    if not (f and f:IsShown() and data) then return false end
    for i = offset + 1, math.min(#data, offset + ROWS) do
        local r = data[i]
        if r and (r.id == id or r.out == id or r.itemID == id) then return true end
    end
    return false
end

function GP:RefreshUI()
    if not f or not f:IsShown() then updateDisenchant(false); return end
    local key = current()
    local t = TAB[key]

    for _, b in ipairs(tabButtons) do
        local on = b.key == S().tab
        b.under:SetShown(on)
        b.bg:SetShown(on)
        b.fs:SetTextColor(on and GOLD[1] or 0.62, on and GOLD[2] or 0.6, on and GOLD[3] or 0.55)
        b.ic:SetDesaturated(not on)
    end

    buildControls(t, S().tab)
    updateDisenchant(key == "bags")

    data = cachedRows(t, key)
    GP:ApplySort(t, data)
    if self.scrollToTop then offset, self.scrollToTop = 0, nil end
    offset = math.max(0, math.min(offset, #data - ROWS))
    layoutColumns()
    local emptyText = type(t.empty) == "function" and t.empty() or L[t.empty or ""]
    f.empty:SetText(emptyText)
    f.empty:SetShown(#data == 0)
    if #data == 0 then
        for i, h in ipairs(f.headers) do h:Hide(); f.headerBtns[i]:Hide() end
    end
    f.hero:SetText(t.hero(data) or grey(L["Nothing to suggest yet."]))

    local profs = {}
    for name, p in pairs(self:MyProfessions()) do
        profs[#profs + 1] = string.format("%s %s", L[name], p.rank and grey(tostring(p.rank)) or "")
    end
    table.sort(profs)
    f.who:SetText(string.format(L["Level %d %s   %s"], UnitLevel("player") or 0, UnitClass("player") or "",
        #profs > 0 and grey("·  ") .. table.concat(profs, grey("  ·  ")) or ""))

    local nPrices = 0
    for _ in pairs(self.db.prices) do nPrices = nPrices + 1 end
    -- Where prices come from: your scan, prices shared for your realm, Auctionator, or all realms.
    local priceText
    local key = GP.RealmKey and GP.RealmKey()
    local realm = key and self.db.realmPrices and self.db.realmPrices[key]
    local realmNote = realm and realm.day and grey(string.format(L["  ·  + realm prices %s"], date("%d %b", realm.day * 86400 + 43200))) or ""
    if nPrices > 0 then
        local age = time() - (self.db.priceScanTime or 0)
        local scanned = ago(age)
        if age > 3 * 86400 then scanned = "|cffff9944" .. scanned .. "|r" end
        priceText = string.format(L["|cffffffff%d|r prices  ·  scanned %s"], nPrices, scanned) .. realmNote
    elseif realm then
        local n = 0
        for _ in pairs(realm.items or {}) do n = n + 1 end
        priceText = string.format(L["|cffffffff%d|r prices shared for your realm  ·  %s"], n, date("%d %b", (realm.day or 0) * 86400 + 43200))
    elseif GP.TSMPrice and TSM_API and S().useTSM ~= false then
        priceText = L["Prices from TSM"]
    elseif Auctionator and Auctionator.API then
        priceText = L["Prices from Auctionator"]
    elseif self:CommunityInfo() and self:CommunityInfo().allPrices then
        priceText = L["|cffff9944Prices from all realms (rough): press Scan AH at the auction house for yours.|r"]
    else
        priceText = L["|cffff9944No AH prices yet: open the auction house and press Scan AH.|r"]
    end
    local days = 0
    for _ in pairs(self.db.scanDays or {}) do days = days + 1 end
    local ownKills, nFriends = 0, 0
    for _, m in pairs(self.db.mobs) do ownKills = ownKills + (m.kills or 0) end
    for uid in pairs(self.db.shared) do if uid ~= "community" then nFriends = nFriends + 1 end end
    local extra = ""
    if nFriends > 0 and S().useShared then extra = string.format(L[" + %d friends"], nFriends) end
    f.footer:SetText(string.format(L["%s  ·  %s of history  ·  %d of your kills%s"], priceText, plural(days, "day"), ownKills, extra))
    local com = self:CommunityInfo()
    local line
    if com and com.time and com.time > 0 then
        local age = (time() - com.time) / 86400
        line = string.format(L["%sCommunity data from %s|r  ·  %s"], age > 14 and "|cffff9944" or "|cff88ccff",
            date("%d %b", com.time), plural(com.contributors or 0, "player"))
        if age > 14 then line = line .. L["  ·  |cffff9944old: click to get the newest|r"] end
    else
        line = L["|cffff9944No community data yet: click to import it|r"]
    end
    if not S().useShared then line = line .. grey(L["  (turned off in Options on the Farm tab)"]) end
    local here = self:CurrentZone()
    if here and S().useShared then
        local zm, zk = self:CommunityInZone(here)
        if zm > 0 then line = line .. string.format(L["  ·  in %s: |cffffffff%s|r from others"], GP.ZoneName(here), string.format(L["%s, %s"], plural(zm, "mob"), plural(zk, "kill"))) end
    end
    local unshared = self:UnsharedKills()
    if unshared > 0 then line = line .. string.format(L["  ·  |cffffd040%d of your kills not shared yet|r"], unshared) end
    f.comm.text:SetText(line)
    -- The Share button lights up and shows the count once there's a good batch to share.
    if f.export then
        local due = unshared >= 100
        f.export:SetLabel(due and string.format(L["Share data (%d)"], unshared) or L["Share data"])
        f.export:SetPrimary(due)
    end

    self:RefreshScanButton()

    self:DrawSession()
    self:DrawRows()
end

local scanWake
function GP:RefreshScanButton()
    if not (f and f.scan) then return end
    local canScan = self:CanScan()
    -- Greyed out while the game's 15-minute wait runs: light it up again by itself when it ends
    -- (nothing else redraws the button just because time passed).
    local wait = (GP.SCAN_THROTTLE or 900) - (time() - (self.db.priceScanTime or 0))
    if not canScan and wait > 0 and not scanWake then
        scanWake = true
        local due = time() + wait
        C_Timer.After(wait + 1, function()
            scanWake = nil
            if time() >= due then GP:RefreshScanButton() end
        end)
    end
    f.scan.label:SetTextColor(canScan and GOLD[1] or 0.5, canScan and GOLD[2] or 0.5, canScan and GOLD[3] or 0.5)
    local p = self.scanProgress
    local label = L["Scan AH"]
    if p then label = p == 0 and L["Waiting for AH..."] or string.format(L["Scanning %d%%"], math.floor(p * 100))
    elseif wait > 0 then label = string.format(L["Scan AH in %d min"], math.ceil(wait / 60)) end
    f.scan:SetLabel(label)
end

local function place()
    local pos = GP.db.positions.HaulwiseFrame
    f:ClearAllPoints()
    if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("CENTER") end
end

function GP:ShowUI()
    if not f then build(); place() end
    self.db.settings.winShown = true
    f:Show()
    self:RefreshUI()
end

function GP:ToggleUI()
    if f and f:IsShown() then f:Hide() else self:ShowUI() end
end
