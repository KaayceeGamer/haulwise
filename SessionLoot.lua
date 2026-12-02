-- Haulwise: what a session gave, item by item. Click the session line on the HUD for the one
-- running now, or a saved session on Farm > Sessions.
local _, GP = ...
local L = GP.L

local SOURCES = { "mob", "gather", "fish", "container" }

-- Rows for a session: { id, qty, value } best first, then junk, other and coins as summary lines.
-- s is the running session (all its items) or a saved one (its 30 best, junk and other kept).
function GP:SessionBreakdown(s)
    local out, total = {}, 0
    local worth = function(id, qty) return qty * (GP:ItemValue(id) or 0) end
    local junkN, junkV = 0, 0
    if s.junk then junkN, junkV = s.junk[1], s.junk[2] end
    local items = {}
    if s.items and s.items[1] then
        for _, e in ipairs(s.items) do items[e[1]] = e[2] end          -- saved: { { id, qty }, ... }
    else
        for id, qty in pairs(s.items or {}) do items[id] = qty end   -- running: { [id] = qty }
    end
    for id, qty in pairs(items) do
        local _, quality = GP.ItemInfo(id)
        local v = worth(id, qty)
        if quality == 0 and not s.junk then
            junkN, junkV = junkN + qty, junkV + v
        else
            out[#out + 1] = { id = id, qty = qty, value = v }
        end
    end
    table.sort(out, function(a, b)
        if a.value ~= b.value then return a.value > b.value end
        return a.id < b.id
    end)
    for _, r in ipairs(out) do total = total + r.value end
    local extra = {}
    if junkN > 0 then extra[#extra + 1] = { label = string.format(L["Junk x%d"], junkN), value = junkV, icon = 133784 }; total = total + junkV end
    if (s.other or 0) > 0 then extra[#extra + 1] = { label = L["Other items"], value = s.other }; total = total + s.other end
    if (s.money or 0) > 0 then extra[#extra + 1] = { label = L["Coins"], value = s.money, icon = 133784 }; total = total + s.money end
    return out, extra, total
end

-- "Kills 70% · Gathering 20% · Fishing 10%", or nil for sessions from before this was kept.
function GP:SessionSources(s)
    if not s.src then return nil end
    local sum = 0
    for _, k in ipairs(SOURCES) do sum = sum + (s.src[k] or 0) end
    if sum <= 0 then return nil end
    local names = { mob = L["Kills"], gather = L["Gathering"], fish = L["Fishing"], container = L["Containers"] }
    local parts = {}
    for _, k in ipairs(SOURCES) do
        local v = s.src[k] or 0
        if v > 0 then parts[#parts + 1] = string.format("%s %d%%", names[k], math.floor(v / sum * 100 + 0.5)) end
    end
    return table.concat(parts, "  |cff8a8880·|r  ")
end

-- The panel -------------------------------------------------------------------------------------

local panel
local WIDTH, INNER, MAX_LIST = 400, 400 - 24 - 22, 380

local function build()
    panel = GP.Panel("HaulwiseSessionLoot", WIDTH, 140, L["What this session gave"])
    panel.rows = {}
    panel.head = panel:CreateFontString(nil, "OVERLAY", "HaulwiseFontGold")
    panel.head:SetPoint("TOPLEFT", 12, -34)
    panel.head:SetWidth(WIDTH - 24)
    panel.head:SetJustifyH("LEFT")
    panel.src = panel:CreateFontString(nil, "OVERLAY", "HaulwiseFontSmall")
    panel.src:SetPoint("TOPLEFT", panel.head, "BOTTOMLEFT", 0, -4)
    panel.src:SetWidth(WIDTH - 24)
    panel.src:SetJustifyH("LEFT")
    panel.src:SetTextColor(0.75, 0.74, 0.7)
    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -74)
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
end

local function grey(t) return "|cff8a8880" .. t .. "|r" end

-- s: a saved session record, or nil for the one running now.
function GP:ShowSessionLoot(s)
    local live = not s
    s = s or self.session
    if not s then return end
    if not panel then build() end
    local f = panel
    f.showing = live and "live" or s
    local items, extra, total = self:SessionBreakdown(s)
    local secs = live and GP.SessionSeconds(s) or (s.secs or 0)
    local earned = live and select(1, GP.SessionEarned()) or ((s.value or 0) + (s.sales or 0))
    local perHour = secs > 0 and earned / secs * 3600 or 0
    local h, m = math.floor(secs / 3600), math.floor(secs % 3600 / 60)
    local when = live and L["This session"] or ((s.inst or (s.zone and GP.ZoneName(s.zone)) or "?") .. grey("  " .. date("%d %b %H:%M", s.t or 0)))
    f.head:SetText(string.format("%s   |cffffffff%s|r  " .. grey("(%s/h, %s)"), when, GP.Coins(total, true), GP.Coins(perHour, true),
        h > 0 and string.format("%d:%02d", h, m) or string.format(L["%d min"], m)))
    f.src:SetText(self:SessionSources(s) or grey(L["Where the loot came from is kept for new sessions only."]))
    for _, r in ipairs(f.rows) do r:Hide() end
    local y, n = 0, 0
    local function share(v) return total > 0 and string.format("%d%%", math.floor(v / total * 100 + 0.5)) or "" end
    local function addRow()
        n = n + 1
        local r = f.rows[n]
        if not r then r = GP.ItemRow(f.child, INNER); f.rows[n] = r end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, y)
        r.right:SetWidth(0)
        r.right:SetWordWrap(false)
        r.tip = nil
        r:SetScript("OnClick", nil)
        r:Show()
        y = y - 22
        return r
    end
    for _, it in ipairs(items) do
        local r = addRow()
        r:SetItem(it.id, nil, nil, it.qty)
        r.right:SetText(grey(share(it.value)) .. "   " .. GP.Coins(it.value, true))
    end
    for _, e in ipairs(extra) do
        local r = addRow()
        r.id, r.link = nil, nil
        r.icon:SetTexture(e.icon or 134400)
        r.name:SetText(grey(e.label))
        r.right:SetText(grey(share(e.value)) .. "   " .. GP.Coins(e.value, true))
    end
    if n == 0 then
        local r = addRow()
        r.icon:SetTexture(nil)
        r.name:SetText(grey(L["Nothing looted yet."]))
        r.right:SetText("")
    end
    local listH = -y + 4
    f.child:SetHeight(listH)
    local shown = math.min(listH, MAX_LIST)
    f.scroll:SetHeight(shown)
    local bar = f.scroll.ScrollBar
    if type(bar) == "table" and bar.Hide then if listH > MAX_LIST then bar:Show() else bar:Hide() end end
    f.note:SetText(L["Values are today's prices: what each item sells for now, or a vendor pays. Junk is grey items."])
    f:SetHeight(74 + shown + 8 + (f.note:GetStringHeight() or 24) + 12)
    if not f:IsShown() then
        f:ClearAllPoints()
        local pos = GP.db.positions and GP.db.positions.HaulwiseSessionLoot
        if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("CENTER", UIParent, "CENTER", 0, 60) end
    end
    f:Show()
end

-- The running session's panel follows new loot.
function GP:RefreshSessionLoot()
    if panel and panel:IsShown() and panel.showing == "live" then self:ShowSessionLoot() end
end
