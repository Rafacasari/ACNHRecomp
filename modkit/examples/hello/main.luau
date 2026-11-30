-- A test of the whole API: the save (typed), a hook, a window with buttons.
local acnh = require("@acnh")
local acnhUi = require("@acnh/ui")

local frames = 0
local sequences = 0
local showPockets = true
local logged = false

acnhUi.onSequence(function(sequence, name)
    sequences += 1
    if sequences <= 5 then
        print(`UI sequence {name} opened`)
    end
end)

game.onFrame(function()
    frames += 1

    local land = acnh.land()
    local players = acnh.players()
    if land and #players > 0 and not logged then
        logged = true
        print(`island "{land.LandId.Name.TownName.Buffer}" after {frames} frames, {#players} resident(s)`)
        for _, player in players do
            local birthday = player.save.BirthDay
            print(`  {player.index}: "{player.name}", birthday {birthday.Month}/{birthday.Day}`)
        end
    end

    overlay.window("Hello from Luau", function()
        overlay.text(`frame {frames}, {sequences} UI sequences opened`)
        if not land or #players == 0 then
            overlay.text("no save loaded yet")
            return
        end

        overlay.text(`island: {land.LandId.Name.TownName.Buffer}`)
        if overlay.button("Log residents again") then
            logged = false
        end

        showPockets = overlay.checkbox("Pockets", showPockets)
        for _, player in players do
            overlay.text(`resident {player.index}: {player.name}`)
            if showPockets then
                local items = {}
                for _, item in player:pockets() do
                    if not item:isEmpty() then
                        table.insert(items, item:name())
                    end
                end
                overlay.text("  items: " .. table.concat(items, ", "))
            end
        end
    end)
end)
