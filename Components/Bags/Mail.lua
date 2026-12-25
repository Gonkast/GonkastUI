local _, ns = ...

local M = ns:NewModule("Mail")
M.label = "Mail"
M.standDowns = { "Postal", "TradeSkillMaster" }
M.defaults = { profile = { point = false }, factionrealm = { chars = {}, recent = {}, gone = {} } }

local C = ns.Canvas
local Pad = ns.Pad

local W, TOP, BODY, GAP = 900, 116, 336, 12
local LEFT, RIGHT = 380, 468
local ROW_W, ROW_H, ROW_STEP = 352, 44, 47
local INNER = RIGHT - 16
local MINI, MINIS = 30, 3
local TAB_W, TAB_H = 116, 28
local BIG, SMALL = 44, 30
local MAX_IN, MAX_OUT = ATTACHMENTS_MAX_RECEIVE or 16, ATTACHMENTS_MAX_SEND or 12
local OUT, OUT_STEP = 34, 37.5
local WAIT, TRIES = 0.15, 8
local RECENT = 8
local PATIENCE = 12
local SOON = 4
local LETTER, NOTE = ns.Icons.mailbox, ns.Icons.letter

local V, K, Call
local mails, rows, pals = {}, {}, {}
local query, open, tab, job, sending, sent, waiting, doubt
local Refresh, Queue, Show

local function Good(ok, ...)
    if ok then return ... end
end

local function All(fn, ...)
    if type(fn) ~= "function" then return end
    return Good(pcall(fn, ...))
end

local Say = ns.WindowKit.Say

local function Click() PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856) end
local function NoTip() GameTooltip:Hide() end

local function Tip(b, title, ...)
    GameTooltip:SetOwner(b, "ANCHOR_TOP")
    GameTooltip:AddLine(title, 1, 1, 1)
    for i = 1, select("#", ...) do
        local line = select(i, ...)
        if line then GameTooltip:AddLine(line, 1, 0.82, 0, true) end
    end
    GameTooltip:Show()
end

local function Head(i)
    local _, icon, from, subject, money, cod, days, count, read, _, _, reply, gm = GetInboxHeaderInfo(i)
    return {
        index = i, icon = icon, from = from or UNKNOWN or "Unknown", known = from ~= nil, subject = subject or "",
        money = money or 0, cod = cod or 0, days = days or 0, count = count or 0, read = read and true or false,
        reply = reply and true or false, gm = gm and true or false,
    }
end

local function Key(m) return m.from .. "\1" .. m.subject .. "\1" .. m.cod end

local function Things(i, count)
    local out = {}
    if count > 0 then
        for slot = 1, MAX_IN do
            if HasInboxItem(i, slot) then
                local name, id, texture, n, quality = GetInboxItem(i, slot)
                out[#out + 1] = { slot = slot, name = name or "...", id = id, texture = texture, n = n or 1, quality = quality or 1 }
            end
        end
    end
    return out
end

local function Read()
    wipe(mails)
    for i = 1, (GetInboxNumItems() or 0) do
        local m = Head(i)
        m.key, m.items = Key(m), Things(i, m.count)
        local words = { m.from, m.subject }
        for _, it in ipairs(m.items) do words[#words + 1] = it.name end
        m.search = table.concat(words, " "):lower()
        mails[i] = m
    end
end

local function Find(want)
    if not want then return end
    for d = 0, #mails do
        for _, i in ipairs({ want.index - d, want.index + d }) do
            if mails[i] and mails[i].key == want.key then return mails[i] end
        end
    end
end

local function Same(want)
    Read()
    local m = Find(want)
    if m and m.money == want.money and #m.items == #want.items then return m end
    for _, o in ipairs(mails) do
        if o.key == want.key and o.money == want.money and #o.items == #want.items then return o end
    end
end

local function Room() return (Call(C_Container.CalculateTotalNumberOfFreeBagSlots) or 1) > 0 end

local function Pay(want)
    local m = Same(want)
    if not m then return end
    if m.cod > (GetMoney() or 0) then return Say("You can't afford that.") end
    AutoLootMailItem(m.index)
end

local function Remove(want)
    local m = Same(want)
    if not m then return end
    open = nil
    DeleteInboxItem(m.index)
    Queue()
end

StaticPopupDialogs["GONKASTUI_MAIL_PAY"] = {
    text = "Pay %s to %s and take what is in the letter?",
    button1 = ACCEPT or "Accept", button2 = CANCEL or "Cancel",
    OnAccept = function(_, want) if V and V:IsShown() then Pay(want) end end,
    timeout = 0, exclusive = 1, hideOnEscape = 1, preferredIndex = 3,
}
StaticPopupDialogs["GONKASTUI_MAIL_DELETE"] = {
    text = "This letter still has something in it: %s. Delete it anyway? You can't get it back.",
    button1 = DELETE or "Delete", button2 = CANCEL or "Cancel",
    OnAccept = function(_, want) if V and V:IsShown() then Remove(want) end end,
    timeout = 0, exclusive = 1, showAlert = 1, hideOnEscape = 1, preferredIndex = 3,
}

local function TakeMail(m)
    if job then return end
    m = Same(m)
    if not m then return Queue() end
    if m.cod > 0 then
        if m.cod > (GetMoney() or 0) then return Say("You can't afford that.") end
        return StaticPopup_Show("GONKASTUI_MAIL_PAY", K.Money(m.cod, 3), m.from, m)
    end
    if #m.items > 0 and m.money == 0 and not Room() then return Say("Your bags are full.") end
    if #m.items > 0 or m.money > 0 then
        AutoLootMailItem(m.index)
        Click()
    end
end

local function TakeItem(m, it)
    if job then return end
    m = Same(m)
    if not m then return Queue() end
    if m.cod > 0 then return TakeMail(m) end
    TakeInboxItem(m.index, it.slot)
    Click()
end

local function Stop(why)
    if not job then return end
    job = nil
    if C_Mail then Call(C_Mail.SetOpeningAll, false) end
    if why then Say(why) end
    Queue()
end

local function Target()
    local full
    for i = 1, (GetInboxNumItems() or 0) do
        local m = Head(i)
        if not m.gm and m.cod == 0 then
            local key = Key(m)
            if m.money > 0 and not job.skip[key .. "\1gold"] then return i, 0, key .. "\1gold" end
            if m.count > 0 then
                for slot = MAX_IN, 1, -1 do
                    if HasInboxItem(i, slot) then
                        local _, id, _, _, _, _, currency = GetInboxItem(i, slot)
                        local tag = key .. "\1" .. slot .. "\1" .. (id or 0)
                        if not job.skip[tag] and (currency or not job.failed[id or 0]) then
                            if currency or Room() then return i, slot, tag end
                            full = true
                        end
                    end
                end
            end
        end
    end
    return nil, full
end

local function Step(mine)
    if job ~= mine then return end
    if not (C_Mail and Call(C_Mail.IsCommandPending)) then
        local i, slot, tag = Target()
        if not i then return Stop(slot and "Your bags are full." or nil) end
        job.n = job.tag == tag and job.n + 1 or 1
        job.tag = tag
        if job.n > TRIES then
            job.skip[tag] = true
        elseif slot == 0 then
            TakeInboxMoney(i)
        else
            TakeInboxItem(i, slot)
        end
    end
    C_Timer.After(WAIT, function() Step(mine) end)
end

local function TakeAll()
    if job then return Stop() end
    job = { skip = {}, failed = {}, n = 0 }
    local first, full = Target()
    if not first then
        job = nil
        if full then Say("Your bags are full.") end
        return
    end
    if C_Mail then Call(C_Mail.SetOpeningAll, true) end
    Click()
    Step(job)
    Refresh()
end

local function Days(m)
    if m.days >= 1 then
        local d = math.floor(m.days)
        return d == 1 and "1 day" or d .. " days"
    end
    local h = math.floor(m.days * 24)
    return h > 1 and h .. " hours" or h == 1 and "1 hour" or "Under 1 hour"
end

local function Red(fs) fs:SetTextColor(K.RED[1], K.RED[2], K.RED[3]) end

local function Slot(parent, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.edge, b.icon = C.Slot(b, size, "ARTWORK")
    b.edge:SetPoint("CENTER")
    b.n = K.Text(b, 12, "text", "RIGHT")
    b.n:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -4, 4)
    b:SetScript("OnLeave", NoTip)
    return b
end

local function Paint(b, it)
    C.SetIcon(b.icon, it.texture)
    b.n:SetText(it.n > 1 and it.n or "")
    K.EdgeColor(b.edge, it.quality)
end

local function ItemTip(b)
    if not (b.mail and b.it) then return end
    K.TipBeside(b, V)
    GameTooltip:SetInboxItem(b.mail.index, b.it.slot)
    if b.mail.cod > 0 then GameTooltip:AddLine("Costs " .. K.Money(b.mail.cod, 3), K.RED[1], K.RED[2], K.RED[3]) end
    GameTooltip:Show()
end

local function ItemClick(b)
    if not (b.mail and b.it) then return end
    local link = IsModifiedClick() and Call(GetInboxItemLink, b.mail.index, b.it.slot)
    if link and HandleModifiedItemClick(link) then return end
    TakeItem(b.mail, b.it)
end

local function Bar(parent, w, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local back = b:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(b)
    back:SetColorTexture(0, 0, 0, 0.22)
    b.on = b:CreateTexture(nil, "BORDER")
    b.on:SetAllPoints(b)
    b.on:SetColorTexture(K.GOLD[1], K.GOLD[2], K.GOLD[3], 0.16)
    b.on:Hide()
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(b)
    hl:SetColorTexture(0.85, 0.90, 1, 0.08)
    b.name = C.Names(K.Text(b, 13, "text"))
    b.sub = C.Names(K.Text(b, 12, "sub"))
    return b
end

local function RowClick(b, mouse)
    local m = b.mail
    if not m then return end
    if mouse == "RightButton" or IsModifiedClick("MAILAUTOLOOTTOGGLE") then return TakeMail(m) end
    open = m
    PlaySound(SOUNDKIT and SOUNDKIT.IG_ABILITY_PAGE_TURN or 836)
    V.letter.Top()
    Refresh()
end

local function RowTip(b)
    local m = b.mail
    if not m then return end
    K.TipBeside(b, V)
    GameTooltip:AddLine(m.subject ~= "" and m.subject or m.from, 1, 1, 1, true)
    for _, it in ipairs(m.items) do
        local q = K.QUALITY[it.quality] or K.QUALITY[1]
        GameTooltip:AddLine((it.n > 1 and it.n .. " " or "") .. it.name, q[1], q[2], q[3])
    end
    if m.cod > 0 then
        GameTooltip:AddLine("Costs " .. K.Money(m.cod, 3), K.RED[1], K.RED[2], K.RED[3])
    elseif #m.items > 0 or m.money > 0 then
        GameTooltip:AddLine("Right-click: take everything in it", 1, 0.82, 0)
    end
    GameTooltip:Show()
end

local function MakeRow(i)
    local b = Bar(V.inbox.child, ROW_W, ROW_H)
    b:SetPoint("TOPLEFT", V.inbox.child, "TOPLEFT", 0, -2 - (i - 1) * ROW_STEP)
    b.edge, b.icon = C.Slot(b, 36, "ARTWORK")
    b.edge:SetPoint("CENTER", b, "LEFT", 22, 0)
    K.EdgeColor(b.edge)
    b.gem = b:CreateTexture(nil, "OVERLAY", nil, 3)
    b.gem:SetTexture(C.SkinFile("fx\\gem"))
    b.gem:SetTexCoord(0, 26 / 32, 0, 1)
    b.gem:SetSize(11, 13)
    b.gem:SetVertexColor(K.GOLD[1], K.GOLD[2], K.GOLD[3])
    b.gem:SetPoint("CENTER", b, "TOPLEFT", 6, -6)
    b.name:SetPoint("TOPLEFT", b, "TOPLEFT", 48, -6)
    b.sub:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 48, 6)
    b.coins = K.Text(b, 12, "text", "RIGHT")
    b.coins:SetPoint("TOPRIGHT", b, "TOPRIGHT", -7, -7)
    b.days = K.Text(b, 12, "sub", "RIGHT")
    b.days:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -7, 6)
    b.more = K.Text(b, 12, "sub", "RIGHT")
    b.minis = {}
    for k = 1, MINIS do
        local s = Slot(b, MINI)
        s:SetScript("OnClick", ItemClick)
        s:SetScript("OnEnter", ItemTip)
        b.minis[k] = s
    end
    b:SetScript("OnClick", RowClick)
    b:SetScript("OnEnter", RowTip)
    b:SetScript("OnLeave", NoTip)
    return b
end

local function FillRow(b, m)
    b.mail = m
    b.on:SetShown(open ~= nil and open.index == m.index)
    b.gem:SetShown(not m.read)
    C.SetIcon(b.icon, m.icon or LETTER)
    b.icon:SetDesaturated(m.read)
    b.name:SetText(m.from)
    C.Paint(b.name, m.read and "sub" or "title")
    b.sub:SetText(m.subject)
    C.Paint(b.sub, m.read and "muted" or "text")
    b.coins:SetText(m.cod > 0 and K.Money(m.cod, 2) or m.money > 0 and K.Money(m.money, 2) or "")
    if m.cod > 0 then Red(b.coins) else C.Paint(b.coins, "text") end
    b.days:SetText(Days(m))
    if m.days < SOON then Red(b.days) else C.Paint(b.days, "sub") end
    local side = math.max(K.Width(b.coins), K.Width(b.days)) + 13
    local n = math.min(MINIS, #m.items)
    for k, s in ipairs(b.minis) do
        local it = k <= n and m.items[k] or nil
        s.mail, s.it = m, it
        s:SetShown(it ~= nil)
        if it then
            Paint(s, it)
            s:SetPoint("RIGHT", b, "RIGHT", -side - (n - k) * (MINI + 2), 0)
        end
    end
    local taken = side + n * (MINI + 2)
    b.more:SetText(#m.items > n and "+" .. #m.items - n or "")
    b.more:SetPoint("RIGHT", b, "RIGHT", -taken - 3, 0)
    if #m.items > n then taken = taken + K.Width(b.more) + 5 end
    b.name:SetWidth(ROW_W - 48 - taken - 4)
    b.sub:SetWidth(ROW_W - 48 - taken - 4)
    b:Show()
end

local function Line(label, value) return "|cffb9a684" .. label .. "|r  " .. value end

local function Invoice(i)
    local kind, item, who, bid, _, deposit, cut, _, hour, minute, count, commerce = All(GetInboxInvoiceInfo, i)
    if not kind then return end
    bid, deposit, cut = bid or 0, deposit or 0, cut or 0
    item = (item or "") .. ((count or 1) > 1 and " x" .. count or "")
    local out = {}
    if kind == "buyer" then
        out[1] = Line("You bought", item)
        if not commerce then out[2] = Line("Seller", who or "Several sellers") end
        out[#out + 1] = Line("You paid", K.Money(bid, 3))
        return table.concat(out, "\n")
    end
    out[1] = Line("You sold", item)
    if not commerce then out[2] = Line("Buyer", who or "Several buyers") end
    if kind == "seller" then
        out[#out + 1] = Line("Price", K.Money(bid, 3))
        out[#out + 1] = Line("Deposit returned", K.Money(deposit, 3))
        out[#out + 1] = Line("Auction house cut", K.Money(cut, 3))
        out[#out + 1] = Line("You receive", K.Money(bid + deposit - cut, 3))
    else
        out[#out + 1] = Line("On its way", K.Money(bid + deposit - cut, 3))
        local when = hour and Call(GameTime_GetFormattedTime, hour, minute or 0, true)
        if when then out[#out + 1] = Line("Arrives at", when) end
    end
    return table.concat(out, "\n")
end

local function Order(i)
    local info = C_Mail and Call(C_Mail.GetCraftingOrderMailInfo, i)
    local why = Enum and Enum.RcoCloseReason
    if not (info and why) then return end
    if info.reason == why.Cancel then return CRAFTING_ORDER_MAIL_CANCELED_BODY end
    if info.reason == why.Expire then return CRAFTING_ORDER_MAIL_EXPIRED_BODY end
    local out = { Line("Order", info.recipeName or "") }
    if info.reason == why.CrafterFulfill then
        out[2] = Line("Customer", info.customerName or "")
        out[3] = Line("Commission", K.Money(info.commissionPaid or 0, 3))
    else
        out[2] = Line(info.reason == why.Reject and "Declined by" or "Crafted by", info.crafterName or "")
        if info.reason == why.Fulfill then out[3] = Line("Commission paid", K.Money(info.commissionPaid or 0, 3)) end
        if info.crafterNote and info.crafterNote ~= "" then out[#out + 1] = "\n" .. info.crafterNote end
    end
    return table.concat(out, "\n")
end

local function Letter()
    local L, m = V.letter, open
    L.hint:SetShown(m == nil)
    L.body:SetShown(m ~= nil)
    if not m then
        L.hint:SetText(#mails == 0 and "No mail" or "Pick a letter to read it")
        return
    end
    local text, _, _, takeable, invoice, order = GetInboxText(m.index)
    local created = select(11, GetInboxHeaderInfo(m.index))
    local extra = invoice and Invoice(m.index) or order and Order(m.index) or nil
    text = text and text ~= "" and text or nil
    if extra then text = text and text .. "\n\n" .. extra or extra end
    L.from:SetText(m.from)
    L.subject:SetText(m.subject)
    L.left:SetText("Expires in " .. Days(m))
    if m.days < SOON then Red(L.left) else C.Paint(L.left, "sub") end
    L.from:SetWidth(INNER - K.Width(L.left) - 12)
    L.text:SetText(text or "There is no message with this letter.")
    C.Paint(L.text, text and "text" or "muted")
    L.Fit(L.area:GetHeight() - 12, L.text:GetStringHeight() + 4)

    local copy = takeable and not created and text and true or false
    local n = #m.items + (copy and 1 or 0)
    local size = n * (BIG + 4) <= INNER and BIG or SMALL
    local per = math.floor((INNER + 3) / (size + 3))
    for k, s in ipairs(L.slots) do
        local it = m.items[k]
        local keep = copy and k == n
        s.mail, s.it, s.keep = m, it, keep
        s:SetShown(it ~= nil or keep)
        if it or keep then
            s:SetScale(size / BIG)
            s:SetPoint("TOPLEFT", L.panel, "TOPLEFT", (8 + ((k - 1) % per) * (size + 3)) * BIG / size, (-206 - math.floor((k - 1) / per) * (size + 3)) * BIG / size)
            if keep then
                C.SetIcon(s.icon, NOTE)
                s.n:SetText("")
                K.EdgeColor(s.edge)
            else
                Paint(s, it)
            end
        end
    end
    local pay = m.cod > 0
    L.cash:SetShown(pay or m.money > 0)
    L.cash.text:SetText(pay and "Costs  " .. K.Money(m.cod, 3) or K.Money(m.money, 3))
    if pay then Red(L.cash.text) else C.Paint(L.cash.text, "text") end
    L.cash:SetWidth(K.Width(L.cash.text) + 6)

    local full = #m.items > 0 or m.money > 0
    L.take.label:SetText(pay and "Pay and take" or "Take all")
    L.take:SetAlpha(full and not job and 1 or 0.45)
    L.reply:SetShown(m.known and m.reply and m.from ~= UnitName("player"))
    L.drop.label:SetText(InboxItemCanDelete(m.index) and "Delete" or "Return")
    L.report:SetShown(Call(CanComplainInboxItem, m.index) and ReportInfo ~= nil and ReportFrame ~= nil)
end

local function Drop()
    if not open or job then return end
    local m = Same(open)
    if not m then return Queue() end
    Click()
    if not InboxItemCanDelete(m.index) then
        open = nil
        ReturnInboxItem(m.index)
        return Queue()
    end
    if #m.items > 0 or m.money > 0 then
        local what = m.items[1] and m.items[1].name .. (#m.items > 1 and " and " .. #m.items - 1 .. " more" or "") or K.Money(m.money, 3)
        return StaticPopup_Show("GONKASTUI_MAIL_DELETE", what, nil, m)
    end
    Remove(m)
end

local function Report()
    if not open then return end
    local info = Call(function() return ReportInfo:CreateMailReportInfo(Enum.ReportType.Mail, open.index) end)
    if info then pcall(ReportFrame.InitiateReport, ReportFrame, info, open.from) end
end

local function Trim(e) return strtrim(e:GetText() or "") end

local function Surnames() return RegionalUniqueNamesEnabled and Call(RegionalUniqueNamesEnabled) and true or false end

local function Me()
    local name, surname = (UnitNameUnmodified or UnitName)("player")
    if Surnames() and type(surname) == "string" and surname ~= "" then return name .. " " .. surname end
    return name
end

local function Outgoing()
    local out = {}
    for i = 1, MAX_OUT do
        if HasSendMailItem(i) then
            local name, _, texture, n, quality = GetSendMailItem(i)
            out[#out + 1] = { slot = i, name = name or "...", texture = texture, n = n or 1, quality = quality or 1 }
        end
    end
    return out
end

local function Copper()
    local S = V.send
    local function N(e) return tonumber(e:GetText() or "") or 0 end
    return N(S.gold) * 10000 + N(S.silver) * 100 + N(S.copper)
end

local function Subject(items)
    local own = Trim(V.send.subject)
    if own ~= "" then return own end
    local it = items[1]
    if it then return it.name .. (it.n > 1 and " (" .. it.n .. ")" or "") end
    return Copper() > 0 and not V.send.cod and "Money" or "No subject"
end

local function Ago(t)
    local d = math.floor((time() - t) / 86400)
    return d <= 0 and "Mailed today" or d == 1 and "Mailed yesterday" or "Mailed " .. d .. " days ago"
end

local function Realm(name) return (name:gsub("[%s%-]", "")) end

local function Reach(realm)
    if not ns.API.IsSafeString(realm) or realm == "" then return "" end
    realm = Realm(realm)
    if realm == Realm(GetRealmName() or "") then return "" end
    for _, near in ipairs(GetAutoCompleteRealms and Call(GetAutoCompleteRealms) or {}) do
        if Realm(near) == realm then return "-" .. realm end
    end
end

local function Mine()
    local out, skip, full = {}, {}, Surnames()
    for key, side in pairs(M.db.sv and M.db.sv.factionrealm or {}) do
        if side ~= M.db.factionrealm and type(side) == "table" then
            local realm = key:match("^%a+ %- (.+)$")
            for name in pairs(side.chars or {}) do skip[(full and name or name .. " - " .. (realm or "")):lower()] = true end
        end
    end
    local function Add(name)
        if name and not M.db.factionrealm.gone[name] and (not full or name:find(" ", 1, true)) then out[name] = true end
    end
    for name in pairs(M.db.factionrealm.chars) do Add(name) end
    for key in pairs(ns.db and ns.db.sv and ns.db.sv.profileKeys or {}) do
        if not skip[key:lower()] then
            local name, realm = key:match("^(.-) %- (.+)$")
            if name and not full then
                local tail = Reach(realm)
                Add(tail and name .. tail)
            elseif full and not name then
                Add(key)
            end
        end
    end
    return out
end

local function Friends(Add)
    local away = {}
    for i = 1, (C_FriendList and Call(C_FriendList.GetNumFriends) or 0) do
        local f = Call(C_FriendList.GetFriendInfoByIndex, i)
        if f and f.connected then Add(f.name, "Friend · Online") elseif f then away[#away + 1] = f.name end
    end
    for i = 1, (C_BattleNet and Call(BNGetNumFriends) or 0) do
        local f = Call(C_BattleNet.GetFriendAccountInfo, i)
        local g = f and f.gameAccountInfo
        local name = g and g.isOnline and g.wowProjectID == WOW_PROJECT_ID and g.characterName
        if ns.API.IsSafeString(name) and (not g.factionName or g.factionName == UnitFactionGroup("player")) then
            local realm = Reach(g.realmName)
            if realm then Add(name .. realm, "Friend · Online") end
        end
    end
    for _, name in ipairs(away) do Add(name, "Friend") end
end

local function People()
    local out, seen = {}, { [Me():lower()] = true }
    local own, order = Mine(), {}
    local function Add(name, sub, recent, mine)
        if type(name) ~= "string" or name == "" or seen[name:lower()] then return end
        seen[name:lower()] = true
        out[#out + 1] = { name = name, sub = sub, recent = recent, mine = mine }
    end
    for _, r in ipairs(M.db.factionrealm.recent) do Add(r.name, own[r.name] and "Your character" or Ago(r.time), true, own[r.name]) end
    for name in pairs(own) do order[#order + 1] = name end
    table.sort(order)
    for _, name in ipairs(order) do Add(name, "Your character", nil, true) end
    Friends(Add)
    local typed = Trim(V.send.to):lower()
    if typed == "" or seen[typed] then return out end
    if IsInGuild and IsInGuild() then
        for i = 1, (GetNumGuildMembers() or 0) do
            local name = Call(GetGuildRosterInfo, i)
            if name then Add(Ambiguate and Ambiguate(name, "none") or name, "Guild") end
        end
    end
    local found = {}
    for _, p in ipairs(out) do
        if p.name:lower():find(typed, 1, true) == 1 then found[#found + 1] = p end
    end
    return found
end

local function PalClick(b, mouse)
    local p = b.person
    if not p then return end
    if mouse == "RightButton" then
        local list = M.db.factionrealm.recent
        for i = #list, 1, -1 do if list[i].name == p.name then tremove(list, i) end end
        if p.mine then M.db.factionrealm.gone[p.name] = true end
        NoTip()
        return Refresh()
    end
    Click()
    sent = nil
    V.send.to:SetText(p.name)
    V.send.to:ClearFocus()
    Refresh()
end

local function PalTip(b)
    if b.person and (b.person.recent or b.person.mine) then Tip(b, b.person.name, "Right-click: forget") end
end

local function Pals()
    local list, typed = People(), Trim(V.send.to):lower()
    for i, p in ipairs(list) do
        local b = pals[i]
        if not b then
            b = Bar(V.people.child, ROW_W, ROW_H)
            b:SetPoint("TOPLEFT", V.people.child, "TOPLEFT", 0, -2 - (i - 1) * ROW_STEP)
            b.name:SetPoint("TOPLEFT", b, "TOPLEFT", 12, -6)
            b.sub:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 12, 6)
            b.name:SetWidth(ROW_W - 24)
            b:SetScript("OnClick", PalClick)
            b:SetScript("OnEnter", PalTip)
            b:SetScript("OnLeave", NoTip)
            pals[i] = b
        end
        b.person = p
        b.name:SetText(p.name)
        b.sub:SetText(p.sub)
        local on = p.name:lower() == typed
        b.on:SetShown(on)
        C.Paint(b.name, on and "title" or "text")
        b:Show()
    end
    for i = #list + 1, #pals do
        pals[i].person = nil
        pals[i]:Hide()
    end
    V.people.none:SetShown(#list == 0)
    V.people.none:SetText(typed == "" and "Friends and recent names show up here" or "Nobody by that name yet")
    V.people.Fit(V.people.panel:GetHeight() - 12, 2 + #list * ROW_STEP)
end

local function CanCod(items)
    return #items > 0 and not (C_Mail and C_Mail.IsCODEnabled and not Call(C_Mail.IsCODEnabled))
end

local function Compose()
    local S, items = V.send, Outgoing()
    local bySlot = {}
    for _, it in ipairs(items) do bySlot[it.slot] = it end
    for i, s in ipairs(S.slots) do
        local it = bySlot[i]
        s.it = it
        s.icon:SetShown(it ~= nil)
        if it then Paint(s, it) else
            s.n:SetText("")
            K.EdgeColor(s.edge)
        end
    end
    local can = CanCod(items)
    if not can then S.cod = false end
    for _, r in ipairs(S.pays) do
        local on = r.cod == (S.cod or false)
        r.dot:SetShown(on)
        C.Paint(r.text, on and "title" or "sub")
        r:SetAlpha(r.cod and not can and 0.45 or 1)
    end
    S.subject.hint:SetText(#items > 0 and Subject(items) or "Optional")
    Pals()
end

local function Ready() return Trim(V.send.to) ~= "" and not sending end

local function Foot()
    local r, mine = V.medal, GetMoney() or 0
    V.gold:SetText(K.Money(mine, 2))
    if tab == "send" then
        local cost = GetSendMailPrice() or 0
        r.Icon("letter")
        r.label:SetText(sending and "Sending" or "Send")
        r:SetAlpha(1)
        r.face:SetAlpha(Ready() and 1 or 0.45)
        V.stripName:SetText(sent and "Sent to " .. sent or "Postage")
        V.stripGold:SetText(sent and "" or K.Money(cost, 2))
        if cost > mine then Red(V.stripGold) else C.Paint(V.stripGold, "text") end
        return
    end
    local wait, some = 0, false
    for _, m in ipairs(mails) do
        if m.cod == 0 then
            wait = wait + m.money
            some = some or not m.gm and (m.money > 0 or #m.items > 0)
        end
    end
    r.Icon("mailbox")
    r.face:SetAlpha((some or job) and 1 or 0.45)
    r.label:SetText(job and "Stop" or "Take all mail")
    V.stripName:SetText(wait > 0 and "Waiting for you" or some and "Items waiting for you" or "Nothing left to take")
    V.stripGold:SetText(wait > 0 and K.Money(wait, 2) or "")
    C.Paint(V.stripGold, "text")
end

local function Title()
    local n, total = GetInboxNumItems()
    local new = 0
    for _, m in ipairs(mails) do if not m.read then new = new + 1 end end
    local out = { n == 1 and "1 letter" or (n or 0) .. " letters" }
    if new > 0 then out[#out + 1] = new .. " new" end
    if (total or 0) > (n or 0) then out[#out + 1] = total - n .. " on the way" end
    V.free:SetText(table.concat(out, " · "))
    V.tabs[1].text:SetText((n or 0) > 0 and "Inbox  " .. n or "Inbox")
end

Refresh = function()
    if not (V and V:IsShown()) then return end
    Read()
    if open then open = Find(open) end
    Title()
    for _, b in ipairs(V.tabs) do
        local on = b.key == tab
        b.on:SetShown(on)
        b.off:SetShown(not on)
        C.Paint(b.text, on and "title" or "text")
    end
    V.inbox.panel:SetShown(tab == "in")
    V.letter.panel:SetShown(tab == "in")
    V.people.panel:SetShown(tab == "send")
    V.send.panel:SetShown(tab == "send")
    V.box:SetShown(tab == "in")
    if tab == "send" then
        Compose()
        return Foot()
    end
    local n = 0
    for _, m in ipairs(mails) do
        if not query or m.search:find(query, 1, true) then
            n = n + 1
            rows[n] = rows[n] or MakeRow(n)
            FillRow(rows[n], m)
        end
    end
    for i = n + 1, #rows do
        rows[i].mail = nil
        rows[i]:Hide()
    end
    V.inbox.none:SetShown(n == 0)
    V.inbox.none:SetText(#mails == 0 and "Your mailbox is empty" or "Nothing here")
    V.inbox.Fit(V.inbox.panel:GetHeight() - 12, 2 + n * ROW_STEP)
    Letter()
    Foot()
end

local queued
Queue = function()
    if queued or not (V and V:IsShown()) then return end
    queued = true
    C_Timer.After(0.05, function()
        queued = nil
        Refresh()
    end)
end

Show = function(key)
    tab = key
    sent = nil
    if key == "send" then
        Stop()
        if C_FriendList then Call(C_FriendList.ShowFriends) end
    end
    Call(SetSendMailShowing, key == "send")
    Refresh()
end

local function Clear()
    local S = V.send
    for _, e in ipairs(S.fields) do
        e:SetText("")
        e:ClearFocus()
    end
    S.cod, S.answer = false, nil
end

local function Reply()
    local m = open
    if not m then return end
    local S, prefix = V.send, (MAIL_REPLY_PREFIX or "RE:") .. " "
    Show("send")
    S.to:SetText(m.from)
    S.subject:SetText(m.subject:sub(1, #prefix) == prefix and m.subject or prefix .. m.subject)
    S.answer = m
    S.message:SetFocus()
    Refresh()
end

local function Whole(name)
    if not Surnames() or name:find(" ", 1, true) then return name end
    local first, found = name:lower() .. " "
    for _, p in ipairs(People()) do
        if p.name:lower():sub(1, #first) == first then
            if found then return name end
            found = p.name
        end
    end
    return found or name
end

local function Form()
    local S = V.send
    return table.concat({ Trim(S.to):lower(), Trim(S.subject), S.message:GetText() or "", Copper(), S.cod and "cod" or "" }, "\1")
end

local function Wait()
    local ask = {}
    waiting = ask
    C_Timer.After(PATIENCE, function()
        if waiting ~= ask or not sending then return end
        doubt = { to = sending, form = Form() }
        sending, waiting = nil, nil
        Say(Surnames() and "No answer. Write the full name, with the surname." or "No answer. Check the name.")
        Queue()
    end)
end

local function Send(sure)
    if sending then return end
    local S, items = V.send, Outgoing()
    local to, copper = Trim(S.to), Copper()
    if to == "" then
        S.to:SetFocus()
        return Say("Who is it for?")
    end
    if to:lower() == Me():lower() then return Say("You can't mail the character you are playing.") end
    to = Whole(to)
    if to ~= Trim(S.to) then S.to:SetText(to) end
    local need = (GetSendMailPrice() or 0) + (S.cod and 0 or copper)
    if need > (GetMoney() or 0) then return Say("You can't afford that.") end
    if S.cod then
        if copper == 0 then return Say("Set how much to ask for.") end
        if copper > (MAX_COD_AMOUNT or 10000) * 10000 then return Say("That is more than you can ask for.") end
    end
    if doubt and sure ~= true and doubt.to:lower() == to:lower() then
        return StaticPopup_Show("GONKASTUI_MAIL_AGAIN", to)
    end
    doubt = nil
    SetSendMailCOD(0)
    SetSendMailMoney(0)
    if copper > 0 then
        if S.cod then SetSendMailCOD(copper) else SetSendMailMoney(copper) end
    end
    sending, sent = to, nil
    for _, e in ipairs(S.fields) do e:ClearFocus() end
    local answer = S.answer and S.answer.from:lower() == to:lower() and Find(S.answer)
    SendMail(to, Subject(items), S.message:GetText() or "", answer and answer.index or nil)
    Wait()
    Foot()
end

StaticPopupDialogs["GONKASTUI_MAIL_AGAIN"] = {
    text = "Your last letter to %s got no answer, so it may have been sent already. Send this one anyway?",
    button1 = SEND_LABEL or "Send", button2 = CANCEL or "Cancel",
    OnAccept = function() if V and V:IsShown() and tab == "send" then Send(true) end end,
    timeout = 0, exclusive = 1, showAlert = 1, hideOnEscape = 1, preferredIndex = 3,
}

local function Remember(name)
    name = name:sub(1, 1):upper() .. name:sub(2)
    local list = M.db.factionrealm.recent
    for i = #list, 1, -1 do if list[i].name:lower() == name:lower() then tremove(list, i) end end
    tinsert(list, 1, { name = name, time = time() })
    while #list > RECENT do tremove(list) end
    return name
end

local function Sent()
    local late = not sending and doubt
    if not (sending or late) then return end
    local name = Remember(sending or late.to)
    local same = not late or V:IsShown() and Form() == late.form
    sending, doubt = nil, nil
    StaticPopup_Hide("GONKASTUI_MAIL_AGAIN")
    if not V:IsShown() then return end
    if same then Clear() end
    Refresh()
    sent = name
    Foot()
end

local function Part(x, w)
    local p = K.Inset(V, 16)
    p:SetPoint("TOPLEFT", V, "TOPLEFT", K.PAD + x, -TOP)
    p:SetSize(w, BODY)
    p:EnableMouse(true)
    if Pad then Pad.Pass(p) end
    return p
end

local function List(empty)
    local t = { panel = Part(0, LEFT) }
    K.Scroller(t, t.panel, ROW_STEP)
    t.child:SetWidth(ROW_W)
    t.none = K.Text(t.panel, 13, "muted", "CENTER")
    t.none:SetPoint("CENTER")
    t.none:SetText(empty)
    return t
end

local function Action(parent, w, text, click)
    local b = K.ArtButton(parent, "action_btn_secondary", w, 26)
    b.label = K.Text(b, 13, "text", "CENTER")
    b.label:SetPoint("CENTER")
    b.label:SetText(text)
    b:SetScript("OnClick", click)
    return b
end

local function BuildLetter()
    local L = { panel = Part(LEFT + 8, RIGHT) }
    V.letter = L
    L.hint = K.Text(L.panel, 13, "muted", "CENTER")
    L.hint:SetPoint("CENTER")
    local b = CreateFrame("Frame", nil, L.panel)
    b:SetAllPoints(L.panel)
    L.body = b
    L.from = C.Names(K.Text(b, 15, "title"))
    L.from:SetPoint("TOPLEFT", b, "TOPLEFT", 10, -10)
    L.left = K.Text(b, 12, "sub", "RIGHT")
    L.left:SetPoint("TOPRIGHT", b, "TOPRIGHT", -10, -12)
    L.subject = K.Text(b, 12, "sub")
    L.subject:SetPoint("TOPLEFT", b, "TOPLEFT", 10, -31)
    L.subject:SetWidth(INNER - 70)
    local rule = b:CreateTexture(nil, "ARTWORK")
    C.PaintLine(rule, 0.8)
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", b, "TOPLEFT", 8, -51)
    rule:SetPoint("TOPRIGHT", b, "TOPRIGHT", -8, -51)
    L.area = CreateFrame("Frame", nil, b)
    L.area:SetPoint("TOPLEFT", b, "TOPLEFT", 4, -54)
    L.area:SetSize(RIGHT - 8, 146)
    K.Scroller(L, L.area, 34)
    L.text = K.Text(L.child, 14, "text")
    L.text:SetWordWrap(true)
    L.text:SetSpacing(3)
    L.text:SetJustifyV("TOP")
    L.text:SetPoint("TOPLEFT", L.child, "TOPLEFT", 0, -2)
    L.text:SetWidth(INNER - 24)
    L.child:SetWidth(INNER - 14)
    L.slots = {}
    for k = 1, MAX_IN + 1 do
        local s = Slot(b, BIG)
        s:SetScript("OnClick", function(self)
            if self.keep then
                Call(TakeInboxTextItem, self.mail.index)
                return Click()
            end
            ItemClick(self)
        end)
        s:SetScript("OnEnter", function(self)
            if self.keep then return Tip(self, "Keep a copy", "Puts this letter in your bags.") end
            ItemTip(self)
        end)
        L.slots[k] = s
    end
    L.cash = CreateFrame("Button", nil, b)
    L.cash:SetHeight(20)
    L.cash:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 10, 48)
    L.cash.text = K.Text(L.cash, 15, "text")
    L.cash.text:SetPoint("LEFT")
    L.cash:SetScript("OnClick", function()
        if not open or job then return end
        local m = Same(open)
        if not m then return Queue() end
        if m.cod > 0 then return TakeMail(m) end
        TakeInboxMoney(m.index)
        Click()
    end)
    L.cash:SetScript("OnEnter", function(self)
        if open then Tip(self, open.cod > 0 and "What it costs" or "Take the money") end
    end)
    L.cash:SetScript("OnLeave", NoTip)
    L.take = Action(b, 140, "Take all", function() if open then TakeMail(open) end end)
    L.take:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 8, 14)
    L.reply = Action(b, 140, "Reply", Reply)
    L.reply:SetPoint("BOTTOM", b, "BOTTOM", 0, 14)
    L.drop = Action(b, 140, "Delete", Drop)
    L.drop:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -8, 14)
    L.report = CreateFrame("Button", nil, b)
    L.report:SetSize(60, 16)
    L.report:SetPoint("TOPRIGHT", b, "TOPRIGHT", -10, -30)
    local t = K.Text(L.report, 12, "muted", "RIGHT")
    t:SetPoint("RIGHT")
    t:SetText("Report")
    L.report:SetScript("OnClick", Report)
    L.report:SetScript("OnEnter", function(self) Tip(self, "Report this letter", "Tells Blizzard it is spam or abuse.") end)
    L.report:SetScript("OnLeave", NoTip)
end

local function Field(parent, x, y, w, h, letters, hint)
    local box = K.Inset(parent, 12)
    box:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    box:SetSize(w, h)
    local dark = box:CreateTexture(nil, "BACKGROUND", nil, 2)
    dark:SetPoint("TOPLEFT", 3, -3)
    dark:SetPoint("BOTTOMRIGHT", -3, 3)
    dark:SetColorTexture(0, 0, 0, 0.45)
    local e = CreateFrame("EditBox", nil, box)
    e:SetAutoFocus(false)
    e:SetMaxLetters(letters)
    C.StyleText(e, 13)
    C.Paint(e, "text")
    e.box = box
    e.hint = K.Text(box, 13, "muted")
    e.hint:SetText(hint or "")
    local function Hint() e.hint:SetShown((e:GetText() or "") == "" and not e:HasFocus()) end
    e:SetScript("OnEditFocusGained", Hint)
    e:SetScript("OnEditFocusLost", Hint)
    e:SetScript("OnEscapePressed", function() e:ClearFocus() end)
    e:SetScript("OnTextChanged", function(_, typed)
        Hint()
        if typed then sent = nil end
        if e.Changed then e.Changed() end
        if V:IsShown() and tab == "send" then Queue() end
    end)
    local S = V.send
    S.fields[#S.fields + 1] = e
    local at = #S.fields
    e:SetScript("OnTabPressed", function()
        local step = IsShiftKeyDown() and -1 or 1
        S.fields[(at - 1 + step) % #S.fields + 1]:SetFocus()
    end)
    return e
end

local function OneLine(e)
    e:SetPoint("TOPLEFT", e.box, "TOPLEFT", 9, 0)
    e:SetPoint("BOTTOMRIGHT", e.box, "BOTTOMRIGHT", -9, 0)
    e.hint:SetPoint("LEFT", e.box, "LEFT", 11, 0)
    e.hint:SetPoint("RIGHT", e.box, "RIGHT", -9, 0)
    e:SetScript("OnEnterPressed", function() e:ClearFocus() end)
    return e
end

local function Label(parent, x, y, text, role)
    local t = K.Text(parent, 12, role or "sub")
    t:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    t:SetText(text)
    return t
end

local function Message(p)
    local e = Field(p, 8, -58, INNER, 128, 500, "Write your message")
    local area = {}
    K.Scroller(area, e.box, 34)
    e:SetMultiLine(true)
    e:SetParent(area.child)
    e:SetPoint("TOPLEFT", area.child, "TOPLEFT", 5, -2)
    e:SetWidth(INNER - 34)
    area.child:SetWidth(INNER - 24)
    e.hint:SetPoint("TOPLEFT", e.box, "TOPLEFT", 11, -9)
    e.box:EnableMouse(true)
    e.box:SetScript("OnMouseDown", function() e:SetFocus() end)
    local function Fit(seek) area.Fit(116, (e:GetHeight() or 0) + 6, seek) end
    e.Changed = function() Fit() end
    e:SetScript("OnCursorChanged", function(_, _, y) if e:HasFocus() then Fit(-(y or 0)) end end)
    return e
end

local function Coin(p, x, w, letters, icon)
    local e = OneLine(Field(p, x, -274, w, 28, letters, "0"))
    e:SetNumeric(true)
    e:SetJustifyH("RIGHT")
    e.hint:SetJustifyH("RIGHT")
    e:SetPoint("BOTTOMRIGHT", e.box, "BOTTOMRIGHT", -24, 0)
    e.hint:SetPoint("RIGHT", e.box, "RIGHT", -26, 0)
    local t = e.box:CreateTexture(nil, "ARTWORK")
    t:SetTexture(K.CoinFile(icon))
    t:SetSize(19, 19)
    t:SetPoint("RIGHT", e.box, "RIGHT", -8, 0)
    return e
end

local function Radio(p, y, text, cod)
    local b = CreateFrame("Button", nil, p)
    b:SetHeight(24)
    b:SetPoint("TOPLEFT", p, "TOPLEFT", 216, y)
    b.cod = cod
    local ring = b:CreateTexture(nil, "ARTWORK")
    ring:SetSize(16, 16)
    ring:SetPoint("LEFT")
    C.ApplyTexture(ring, "skin/06_circular_medallion")
    b.dot = b:CreateTexture(nil, "OVERLAY")
    b.dot:SetTexture(C.SkinFile("fx\\gem"))
    b.dot:SetTexCoord(0, 26 / 32, 0, 1)
    b.dot:SetSize(7, 8)
    b.dot:SetVertexColor(K.GOLD[1], K.GOLD[2], K.GOLD[3])
    b.dot:SetPoint("CENTER", ring, "CENTER")
    b.text = K.Text(b, 13, "sub")
    b.text:SetPoint("LEFT", ring, "RIGHT", 5, 0)
    b.text:SetText(text)
    b:SetWidth(22 + K.Width(b.text))
    b:SetScript("OnClick", function()
        if cod and not CanCod(Outgoing()) then return Say("Attach something first.") end
        V.send.cod = cod
        Click()
        Refresh()
    end)
    b:SetScript("OnEnter", function(self)
        if cod then Tip(self, text, "They pay this amount to take what you send.") else Tip(self, text, "The amount goes with the letter.") end
    end)
    b:SetScript("OnLeave", NoTip)
    return b
end

local function BuildSend()
    local S = { panel = Part(LEFT + 8, RIGHT), fields = {}, cod = false }
    V.send = S
    local p, half = S.panel, (INNER - 12) / 2
    Label(p, 10, -9, "To")
    S.to = OneLine(Field(p, 8, -25, half, 28, 77, "Character name"))
    Label(p, 22 + half, -9, "Subject")
    S.subject = OneLine(Field(p, 20 + half, -25, half, 28, 64, "Optional"))
    S.message = Message(p)
    local at = Label(p, 10, -196, "Attachments")
    local how = K.Text(p, 12, "muted")
    how:SetPoint("LEFT", at, "RIGHT", 10, 0)
    how:SetText("Right-click an item in your bags, or drop it here")
    S.slots = {}
    for i = 1, MAX_OUT do
        local s = Slot(p, OUT)
        s:SetPoint("TOPLEFT", p, "TOPLEFT", 9 + (i - 1) * OUT_STEP, -214)
        local function Put()
            sent = nil
            ClickSendMailItemButton(i)
        end
        s:SetScript("OnClick", function(self)
            if CursorHasItem and CursorHasItem() then return Put() end
            if not self.it then return end
            local link = IsModifiedClick() and Call(GetSendMailItemLink, i)
            if link and HandleModifiedItemClick(link) then return end
            ClickSendMailItemButton(i, true)
        end)
        s:SetScript("OnReceiveDrag", Put)
        s:SetScript("OnEnter", function(self)
            if not self.it then return end
            K.TipBeside(self, V)
            GameTooltip:SetSendMailItem(i)
            GameTooltip:AddLine("Click: take it out", 1, 0.82, 0)
            GameTooltip:Show()
        end)
        S.slots[i] = s
    end
    S.gold = Coin(p, 8, 86, 7, "Gold")
    S.silver = Coin(p, 98, 50, 2, "Silver")
    S.copper = Coin(p, 152, 50, 2, "Copper")
    S.pays = { Radio(p, -264, "Send money", false), Radio(p, -288, "Ask for payment", true) }
end

local function NavTab(i, key, text)
    local b = K.NavTab(V, TAB_W, TAB_H, text, function()
        Click()
        Show(key)
    end)
    b:SetPoint("TOPLEFT", V, "TOPLEFT", K.PAD + 4 + (i - 1) * (TAB_W + 6), -78)
    b.key = key
    return b
end

local function Leave()
    if not MailFrame:IsShown() then return end
    CloseMail()
    C_Timer.After(0.1, function()
        if MailFrame:IsShown() and not V:IsShown() and not InCombatLockdown() then HideUIPanel(MailFrame) end
    end)
end

local function Build()
    V = K.Window("GonkastUIMailFrame", W, TOP + BODY + GAP + K.STRIP + K.STRIP_Y)
    tab = "in"
    K.Header(V, "Mail", LETTER, function(pt) M.db.profile.point = pt end, function(q)
        query = q
        if V.inbox then
            V.inbox.Top()
            Refresh()
        end
    end)
    V.tabs = { NavTab(1, "in", "Inbox"), NavTab(2, "send", "Send") }
    V.inbox, V.people = List(""), List("")
    BuildLetter()
    BuildSend()

    local strip = K.Strip(V)
    V.strip = strip
    V.stripName = K.Text(strip, 12, "sub")
    V.stripName:SetPoint("BOTTOMLEFT", strip, "LEFT", 14, 2)
    V.stripGold = K.Text(strip, 13, "text")
    V.stripGold:SetPoint("TOPLEFT", strip, "LEFT", 14, -2)
    V.gold = K.Text(strip, 16, "text", "RIGHT")
    V.gold:SetPoint("RIGHT", strip, "RIGHT", -14, 0)
    local r = K.Medal(V, strip, "mail")
    r:SetScript("OnClick", function() if tab == "send" then Send() else TakeAll() end end)
    r:SetScript("OnEnter", function(self)
        if tab == "send" then return Tip(self, "Send the letter") end
        if job then return Tip(self, "Stop") end
        Tip(self, "Take all mail", "Money and items from every letter, except the ones you have to pay for.")
    end)
    r:SetScript("OnLeave", NoTip)
    V.medal = r

    V.Reset = function()
        M.db.profile.point = false
        K.Beside(V, false)
    end
    V:SetScript("OnShow", function()
        K.ApplyScale()
        K.Beside(V, M.db.profile.point)
        open, sending = nil, nil
        V.tabs[2]:SetShown(not (GameLimitedMode_IsActive and Call(GameLimitedMode_IsActive)))
        V.inbox.Top()
        V.people.Top()
        Show("in")
    end)
    V:SetScript("OnHide", function()
        Stop()
        StaticPopup_Hide("GONKASTUI_MAIL_PAY")
        StaticPopup_Hide("GONKASTUI_MAIL_DELETE")
        StaticPopup_Hide("GONKASTUI_MAIL_AGAIN")
        V.edit:SetText("")
        V.edit:ClearFocus()
        Clear()
        Call(SetSendMailShowing, false)
        Leave()
    end)
end

local EVENTS = { "MAIL_INBOX_UPDATE", "MAIL_SEND_INFO_UPDATE", "MAIL_SEND_SUCCESS", "MAIL_FAILED", "MAIL_SUCCESS",
    "MAIL_OPEN_ALL_CANCELED", "SECURE_TRANSFER_CANCEL", "SECURE_TRANSFER_CONFIRM_SEND_MAIL", "SECURE_TRANSFER_CONFIRM_TAKE_MAIL_MONEY", "PLAYER_MONEY",
    "GET_ITEM_INFO_RECEIVED", "GUILD_ROSTER_UPDATE", "FRIENDLIST_UPDATE", "BN_FRIEND_INFO_CHANGED" }

M.OnEnable = function()
    local Bags = ns:GetModule("Bags", true)
    if V or not (Bags and Bags:IsEnabled() and Bags.kit and MailFrame and GetInboxHeaderInfo) then return end
    K = Bags.kit
    Call = K.Call
    local me = Me()
    if Surnames() then M.db.factionrealm.chars[(UnitName("player"))] = nil end
    M.db.factionrealm.chars[me] = true
    M.db.factionrealm.gone[me] = nil
    Build()
    K.Banish(MailFrame)
    if OpenMailFrame then K.Banish(OpenMailFrame) end
    MailFrame:HookScript("OnShow", function() V:Show() end)
    MailFrame:HookScript("OnHide", function() V:Hide() end)
    if SendMailFrame_EnableSendMailButton then
        hooksecurefunc("SendMailFrame_EnableSendMailButton", function()
            sending = nil
            Queue()
        end)
    end
    C.OnRestyle(Queue)
    local ev = CreateFrame("Frame")
    for _, e in ipairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function(_, event, id)
        if event == "MAIL_SEND_SUCCESS" then return Sent() end
        if event == "SECURE_TRANSFER_CONFIRM_SEND_MAIL" then waiting = nil return end
        if event == "MAIL_SUCCESS" and job then job.n = 0 end
        if event == "MAIL_FAILED" then
            if not (id or job) then doubt = nil end
            sending = nil
            if job and id then job.failed[id] = true end
        elseif event == "SECURE_TRANSFER_CANCEL" then
            sending = nil
        elseif event == "MAIL_OPEN_ALL_CANCELED" or event == "SECURE_TRANSFER_CONFIRM_TAKE_MAIL_MONEY" then
            Stop()
        end
        Queue()
    end)
end
