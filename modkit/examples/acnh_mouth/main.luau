-- crackheadakira's acnh_mouth (3.0.3) in Luau: the character maker's four mouth buttons become a scroll list of every
-- row of CharaMakeMouthTypeParam. Needs the mod's romfs (a CharaMake layout with the list, the new mouths' models).
local ui = require("@acnh/ui")
local types = require("./types")

local REQUEST_NONE, REQUEST_FOCUS, REQUEST_DECIDE, REQUEST_UPDATE_ANCHOR = -1, 2, 3, 5
local MOUTH = 6 -- the category, and its group of buttons

local maker -- of the open character maker: seq, list, icons by slot, the mouth of each item, whether it is shown
local face = types.FaceParams.new()

local function makerOf(seq)
    return if maker and maker.seq == seq then maker else nil
end

local function rowCount()
    local rows = types.MakeParamMgr.instance().mouths
    return if rows then rows:rowCount() else 0
end

-- The game's mouths first, then the other rows
local function addMouths(own)
    own.seq.mouths:restore()
    own.mouths = own.seq.mouths:values()
    for mouth = 0, rowCount() - 1 do
        if not table.find(own.mouths, mouth) then
            table.insert(own.mouths, mouth)
        end
    end
    own.seq.mouths:swap(own.mouths)
end

local function post(own, state, item)
    local request = own.seq.request
    if request.state == REQUEST_NONE then
        request.state, request.item, request.category = state, item, MOUTH
    end
end

local function showItem(own, op, slot, item, from)
    local icon = own.icons[slot]
    local mouth = item and own.mouths[item + 1]
    if not icon then
        return
    elseif op == "clear" then
        icon:release()
        return
    end

    face[0] = own.seq.face
    face.mouth = mouth or 0
    if op == "move" then
        icon:moveFrom(own.icons[from], face)
    elseif mouth then
        icon:render(face)
    end
end

ui.pages.CharaMakePage.onBuilt(function(page)
    local panes = page.panes
    local noses, ok = { panes.L_BtnNose_00, panes.L_BtnNose_01, panes.L_BtnNose_02 }, panes.L_BtnOk_00
    local list = page:list("/L_BtnListMouth_00")
    local own = { list = list, icons = {}, mouths = {}, shown = false }
    maker = own

    list:onItem(function(...)
        showItem(own, ...)
    end)
    list:onFocus(function(item)
        post(own, REQUEST_FOCUS, item)
    end)
    list:onDecide(function(item)
        post(own, REQUEST_DECIDE, item)
    end)
    list:onLeave(function(direction, line)
        return if direction == "up" then noses[math.min(line or 1, 2) + 1] else ok
    end)
    for i, nose in noses do
        nose:link("down", list, i - 1)
    end
    ok:link("up", list, 1, true)

    page:onReady(function(seq)
        own.seq = types.CharaMakeSeq(seq)
        for slot, button in list:buttons() do
            local icon = types.PlayerIcon.find(button.childList)
            if icon then
                icon.textures = own.seq.iconTextures
                for _, part in icon.parts do
                    part:reset()
                end
                own.icons[slot] = icon
            end
        end
        addMouths(own)
    end)
    page:onUpdate(function()
        for _, icon in own.icons do
            icon:tick()
        end
    end)
end)

types.CharaMakeSeq.fillMouths:replace(function(original, mouths)
    local ours = maker and maker.seq and maker.seq.mouths == mouths
    if ours then
        mouths:restore()
    end
    original(mouths)
    if ours then
        addMouths(maker)
    end
end)

types.CharaMakeSeq.enterAppear:after(function(seq)
    local own = makerOf(seq)
    if own then
        own.list:setItems(#own.mouths, (table.find(own.mouths, seq.face.mouth) or 1) - 1)
    end
end)

-- UPDATE_ANCHOR links OK up to the old mouth buttons
types.CharaMakeSeq.updatePlay:replace(function(original, seq)
    local anchor = seq.request.state == REQUEST_UPDATE_ANCHOR
    original(seq)
    local own = makerOf(seq)
    if anchor and own and own.shown then
        own.list:relink()
    end
end)

-- Turns a tab's buttons on and off
types.CharaMakeSeq.enableGroup:replace(function(original, seq, group, enable, mode)
    local own = group == MOUTH and makerOf(seq)
    original(seq, group, if own then 0 else enable, mode)
    if own then
        own.shown = bit32.band(enable, 1) == 1
        own.list:setEnabled(own.shown, mode)
    end
end)

types.CharaMakeSeq.enterIdle:before(function(seq)
    local own = makerOf(seq)
    if own then
        maker = nil
        for _, icon in own.icons do
            icon:release()
        end
        seq.mouths:restore()
    end
end)

print("loaded")
