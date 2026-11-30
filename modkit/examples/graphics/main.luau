-- The game's graphics settings (the AAMP files of romfs Env/GameEnv.szs) in a window, to change while it runs. The game
-- loads its files again when it starts: no change is saved.
local types = require("@acnh").types
local names = require("./names")

local settings = game.settings({
    { "shown", true, name = "Show the window" },
    { "modes", false, name = "Show modes and counts", info = "Whole numbers: the game crashes with many it does not expect." },
})

-- What a file sets, by its extension. The game loads others of the same kind, of models and particles
local TITLES = {
    aglblm = "Bloom",
    aglccr = "Color correction",
    aglcube = "Cube maps",
    agldof = "Depth of field",
    agllmap = "Light maps",
    aglatex = "Auto exposure",
    aglfila = "Antialiasing (FXAA)",
    glght = "Lighting",
    gsdw = "Shadows",
}
-- Of whole numbers, the last that works: past it the game's code has none, and 3 needs images it does not make
local LAST = { antialias_type = 2 }
local CHANNELS = { vec2 = { "x", "y" }, vec3 = { "x", "y", "z" }, vec4 = { "x", "y", "z", "w" }, color = { "r", "g", "b", "a" } }

local crcTable = {}
for byte = 0, 255 do
    local crc = byte
    for _ = 1, 8 do
        crc = bit32.bxor(bit32.rshift(crc, 1), if crc % 2 == 1 then 0xedb88320 else 0)
    end
    crcTable[byte] = crc
end

local function crc32(text)
    local crc = 0xffffffff
    for i = 1, #text do
        crc = bit32.bxor(bit32.rshift(crc, 8), crcTable[bit32.band(bit32.bxor(crc, string.byte(text, i)), 0xff)])
    end
    return bit32.bnot(crc)
end

local nameOf = {}
for _, name in names do
    nameOf[crc32(name)] = name
end

local function label(hash)
    return nameOf[hash] or string.format("%08x", hash)
end

local function title(owner)
    return if owner.name and owner.name ~= "" then owner.name else label(owner.hash)
end

local function read(value, kind)
    if kind == "bool" then
        return value.flag
    elseif kind == "f32" then
        return value.number
    elseif kind == "s32" or kind == "u32" then
        return value.integer
    end
    local numbers = {}
    for i = 1, #CHANNELS[kind] do
        numbers[i] = value.numbers[i - 1]
    end
    return numbers
end

local function write(value, kind, to)
    if kind == "bool" then
        value.flag = to
    elseif kind == "f32" then
        value.number = to
    elseif kind == "s32" or kind == "u32" then
        value.integer = to
    else
        for i, number in to do
            value.numbers[i - 1] = number
        end
    end
end

-- ---- what the game loaded ---------------------------------------------------------------------------------------

-- Lists of { name = string, list = ... }: groups of files, of their objects, of those' parameters. The same object of
-- every file of a kind (one for each place the game draws) is one here, and a parameter has the copies of all
local function newList()
    return { byName = {}, list = {} }
end

local function entry(owner, name)
    local own = owner.byName[name]
    if not own then
        own = newList()
        own.name = name
        owner.byName[name] = own
        table.insert(owner.list, own)
    end
    return own
end

local groups = game.keep("groups", newList()) -- the files are only loaded once

local function addObject(group, path, object, file)
    local own = entry(entry(groups, group), path)
    local parameter = object.parameters
    while parameter do
        local kind = parameter:kind()
        if kind == "bool" or kind == "f32" or kind == "s32" or kind == "u32" or CHANNELS[kind] then
            local shown = entry(own, label(parameter.hash))
            shown.kind, shown.hash, shown.owner, shown.copies = kind, parameter.hash, path, shown.copies or {}
            local value = parameter:value()
            shown.copies[parameter._address] = {
                parameter = parameter,
                class = parameter.class,
                value = value,
                initial = read(value, kind),
                object = object,
                file = file,
            }
        end
        parameter = parameter.next
    end
end

local function addList(group, path, list, file)
    local object = list.objects
    while object do
        addObject(group, path .. title(object), object, file)
        object = object.next
    end
    local inner = list.lists
    while inner do
        addList(group, `{path}{title(inner)}/`, inner, file)
        inner = inner.next
    end
end

types.AglList.load:after(function(list)
    local file = types.AglFile(list._address)
    if file.functions.loadFile == types.AglFile.loadFile:address() then
        local group = TITLES[file.extension:text()]
        if group then
            addList(group, "", file, file)
        end
    end
end)

-- Lights and fog are loaded one by one, without a list
types.AglObject.load:after(function(object, _, _, _, list)
    local parameter = if list then nil else object.parameters
    while parameter do
        if label(parameter.hash) == "group" and parameter:kind() == "text32" then
            addObject(`Lights and fog ({parameter:value().text})`, title(object), object)
            return
        end
        parameter = parameter.next
    end
end)

-- Those the game still has: it lets go of some between scenes
local function living(parameter)
    for address, copy in parameter.copies do
        if copy.parameter.class ~= copy.class or copy.parameter.hash ~= parameter.hash then
            parameter.copies[address] = nil
        end
    end
    return parameter.copies
end

-- As the game after it loads one
local function apply(parameter, copy, to)
    write(copy.value, parameter.kind, to)
    copy.object:loaded()
    if copy.file then
        copy.file:loaded()
    end
end

local held = {} -- by parameter: what it was made

-- The game sets some anew each frame, by the time of day, the weather and where the player is
types.SystemTask.postCalc:before(function()
    for parameter, to in held do
        for _, copy in living(parameter) do
            apply(parameter, copy, to)
        end
    end
end)

local function set(parameter, to)
    held[parameter] = to
    print(parameter.owner, parameter.name, if type(to) == "table" then table.concat(to, " ") else to)
end

local function reset(parameter)
    if held[parameter] ~= nil then
        held[parameter] = nil
        for _, copy in living(parameter) do
            apply(parameter, copy, copy.initial)
        end
    end
end

game.onUnload(function()
    for parameter in table.clone(held) do
        reset(parameter)
    end
end)

-- ---- the window -------------------------------------------------------------------------------------------------

-- By what the file has, not by what it was made: that would go faster and faster
local function stepOf(initial)
    return math.max(math.abs(initial), 0.1) / 100
end

local function show(parameter, name)
    local kind = parameter.kind
    local _, copy = next(living(parameter))
    if not copy then
        return
    end

    local now = held[parameter]
    if now == nil then
        now = read(copy.value, kind)
    end
    if kind == "bool" then
        local to = overlay.checkbox(name, now)
        if to ~= now then
            set(parameter, to)
        end
    elseif kind == "color" then
        local to = { overlay.color(name, now[1], now[2], now[3], now[4]) }
        if table.concat(to, " ") ~= table.concat(now, " ") then
            set(parameter, to)
        end
    elseif CHANNELS[kind] then
        for i, channel in CHANNELS[kind] do
            local to = overlay.number(`{name}.{channel}`, now[i], stepOf(copy.initial[i]))
            if to ~= now[i] then
                now = table.clone(now)
                now[i] = to
                set(parameter, now)
            end
        end
    elseif kind == "f32" then
        local to = overlay.number(name, now, stepOf(copy.initial))
        if to ~= now then
            set(parameter, to)
        end
    elseif settings.modes then
        local to = math.clamp(overlay.integer(name, now), math.min(copy.initial, 0), LAST[parameter.name] or math.huge)
        if to ~= now then
            set(parameter, to)
        end
    end
end

local MOST_FOUND = 40
local search = ""

-- By their name or their object's: whether it was searched for any
local function showFound()
    search = overlay.input("Search", search)
    local wanted = string.lower(search)
    if wanted == "" then
        return false
    end
    local found = 0
    for _, group in groups.list do
        for _, object in group.list do
            for _, parameter in object.list do
                local name = `{group.name}: {object.name} {parameter.name}`
                if found < MOST_FOUND and string.find(string.lower(name), wanted, 1, true) then
                    found += 1
                    show(parameter, name)
                end
            end
        end
    end
    return true
end

local function showChanged()
    local changed = {}
    for parameter in held do
        table.insert(changed, parameter)
    end
    if #changed == 0 then
        return
    end
    overlay.section("Changed", function()
        for _, parameter in changed do
            if overlay.button(`Reset {parameter.owner} {parameter.name}`) then
                reset(parameter)
            end
        end
    end)
    if overlay.button("Reset all") then
        for _, parameter in changed do
            reset(parameter)
        end
    end
end

game.onFrame(function()
    if not settings.shown then
        return
    end
    overlay.window("Graphics", function()
        showChanged()
        if showFound() then
            return
        end
        for _, group in groups.list do
            overlay.section(group.name, function()
                for _, object in group.list do
                    overlay.section(object.name, function()
                        for _, parameter in object.list do
                            show(parameter, parameter.name)
                        end
                        if overlay.button("Reset") then
                            for _, parameter in object.list do
                                reset(parameter)
                            end
                        end
                    end)
                end
            end)
        end
    end)
end)
