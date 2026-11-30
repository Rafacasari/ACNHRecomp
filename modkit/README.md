# modkit

Luau mods for a running Switch game. `include/modkit.h` is a C interface: the host (this recomp, an emulator) gives
modkit the guest's memory, calls and hooks; modkit runs the mods. What is known about a game is Luau, in `games/`.

A mod is `mods/<name>/main.luau` in the data folder, enabled in `config.ini` (`game.mods = <name>`).
The launcher's Mods window shows the comment `main.luau` starts with and, once the mod has run, its settings.
A `metadata.json` beside it, as Heaven Tool's mod manager writes, gives it a `Name`, `Author`, `Version`, `Category`,
`Subcategory`, `Tags` and `ProfileUrl` there.
`examples/hello` uses the save, sequences and windows, `examples/acnh_mouth` the game's own pages and lists,
`examples/graphics` the game's graphics settings:

| | |
|---|---|
| `game.onFrame(f)` | `f()` once per frame, on the game's main thread. A function that fails is turned off |
| `game.onUnload(f)`, `game.keep(name, value)`, `game.isLoaded(f)` | For when a mod is loaded again, see below |
| `game.call(address, signature, ...)` | Runs a game function |
| `game.hook(address, signature, f)` | `f(original, ...)` instead of a game function, while the mod loads. When it fails the original runs |
| `game.callback(signature, f)` | An address the game can call (a delegate, a vtable entry), while the mod loads |
| `game.base`, `game.version` | Where main is, the game's version |
| `mem.read(type, address)`, `mem.write(type, address, value)` | `u8` `s8` `u16` `s16` `u32` `s32` `u64` `s64` `f32` `f64` `bool` |
| `mem.copy(to, from, size)` | |
| `mem.string(address, max)`, `mem.utf16(address, units)`, `mem.setutf16(address, units, text)` | Text |
| `mem.alloc(size)`, `mem.temp(size)` | Guest memory for arguments passed by pointer, zeroed: for as long as the game runs, or until the hook, callback or `onFrame` function that runs is done |
| `game.run(f, ...)` | Runs a function as the mod's it is of: its errors are logged, its time is that mod's |
| `game.scope()` | What holds while something runs, see below |
| `game.settings(list)` | What the player can change while it plays, see below |
| `overlay.window(title, f)`, `overlay.text(s)`, `overlay.button(label)`, `overlay.checkbox(label, on)`, `overlay.number(label, value, step)`, `overlay.integer(label, value)`, `overlay.input(label, text)`, `overlay.color(label, r, g, b, a)`, `overlay.section(label, f)` | A window, shown as long as it is called each frame; those with a value return what the user made it, and `f` runs while its section is open |
| `require("@struct")` | Typed memory and functions, see below |
| `require("@acnh")` | `land()`, `players()`, `resident(index)`, `me()` (the save), `villagers()`, `player()`, `actors(class)`, `watch(class, make)`, `stage()` (the world), `types`, `define(classes)`, `is(object, class)`, `cast(object)`, `store(make)`, `item(id, count)`, `message(file, label)` (a text of the game's, in its language) (3.0.3) |
| `acnh.actions.ShopBuyDone`, `acnh.queries.ShopHasBellCount` | What the game's events do and ask, by its names: `run`, `start`, `ask` take hooks, `get(name)` and `set(name, value)` are their parameters |
| `require("@acnh/tables")` | The parameter tables: `tables.ItemParam:find("UniqueID", 123).Price = 1`, `acnh.hash(text)` for `.hshCstringRef` |
| `require("@acnh/ui")` | `pages`, `pageOf(sequence)`, `onSequence(f(sequence, name))`, `onCommands(class, f)`, `useItem(...)`, `bubble(player, text)`, `onMap(f)`, `texture(name)`, see below |
| `require("./file")` | A file of the mod, from the folder of the one that asks (also `../`): what it returns, or `true` |

```lua
local settings = game.settings({
    "Swimming", -- a heading
    { "swim", true, name = "Swim without A", info = "The stick is enough" },
    { "speed", 2, min = 1, max = 5, step = 0.5 },
    { "mode", "calm", options = { "calm", "wild" } },
})
```

`settings.speed` always is what is chosen in the settings screen's Mods page (F1), kept in `config.ini`: read it when it
is needed. A hook stays, so it asks its setting whether to do something.

A signature is `result(arguments)`, a letter each: `p` address, `l` s64, `i` s32, `u` u32, `b` bool, `f` f32, `d` f64,
`v` nothing, `V` (a result) a vector of three f32. A 64-bit value past 2^53 is a `"0x..."` string.

Errors are in the log (`nx.log`) with where they were, each once. A mod that fails while it loads is off: none of its
hooks and functions run. An item the game does not have is an error.

Mods have no files, network or processes, and a run of more than 2 seconds is stopped, but they can write any of the
game's memory: not a sandbox against a mod that wants to break the save.

Hooks and callbacks run on the thread that called the function: ACNH builds its pages on loader threads. One thread
runs Luau at a time, and another can come in while a mod is in the game (`game.call`, `original`), so a mod's variables
may have changed after either. What one hook tells another that runs inside it goes in a scope: only that thread sees it,
and it is as before when `f` is done, also after an error.

```lua
local paying = game.scope()

types.ShopBuyTailorSeq.checkOut:during(paying, function(shop)
    return true -- what paying:get() is until checkOut is done; paying:with(value, f, ...) is so for a function
end)
types.Wallet.total:after(function(player, bells)
    return if paying:get() then bells + types.Savings.total(player) else nil
end)
```

`acnh.me()` is who plays here, `acnh.resident(0)` the first player: `give(item, count)` puts items in the pockets,
`store(item, count)` in the home's storage; `addBells(count)`, `addSavings(count)`, `addMiles(count)` and `addTickets(count)`
(the hotel's) add or, when negative, take. Each returns how many it really was, for when there is no room (or no more to
take). `bells()`, `savings()`, `miles()` and `tickets()` are what there is; `acnh.poki()` and `acnh.addPoki(count)` are of
who plays here. An item is its `UniqueID` or `Label` in
`tables.ItemParam`, `acnh.item(id, quantity)`, or `acnh.recipe(id)`, the card of its DIY recipe. Call them from a hook, not while the game starts.

```lua
local me = acnh.me()
me:give("DreamGlold", 30) -- in stacks
me:addBells(-500)
```

`acnh.villagers()` are those who live here: `id` ("cat23"), `name`, `save`, `actor()`, `friendship(player)` and
`addFriendship(player, change)`, as a gift does. What the game remembers are numbers by name, the `Key` of a table:
`me:flag(key)` (`EventFlagsPlayerParam`), `acnh.flag(key)`, the island's (`EventFlagsLandParam`), `villager:flag(key)`
(`EventFlagsNpcSaveParam`) and, of a villager and a player, `villager:memory(player, key)` (`EventFlagsNpcMemoryParam`);
`setFlag` and `setMemory` set them, up to the `MaxValue` there.

```lua
for _, villager in acnh.villagers() do
    if villager:memory(me, "TalkCountToday") == 0 then
        print(`{villager.name} is at {villager:friendship(me)}`)
    end
end
```

Views are equal (`==`) when they are of the same object, but are not the same key of a table: `acnh.store()` is a table by
the game's objects, `state[player] = {}`. An actor that takes another's place has nothing there. `types.Class.new()` is
kept for as long as the game runs; in a hook, `types.Class.temp()` is gone with it.

## While you write a mod

Turn on "Load mods again when their files change" in the settings screen's Mods page (F1; `mods.reload = 1`). Saving a
`.luau` file of a mod that is on then replaces what it was, in the game as it is, and the screen says so or what is wrong
with it. A file that is not Luau changes nothing: the mod goes on as it was. One that fails as it loads is off until the next.

Nothing is needed for what a mod only asks for: hooks, `onFrame`, windows, settings, `ui.onMap`, `ui.onCommands`,
`ui.onSequence` and `ui.pages`, also of a page that is there, whose `onBuilt` and `onReady` run when it updates next. What it wrote in the game's memory stays, for the mod to put back; and what
it only could get before, it keeps:

```lua
local files = game.keep("files", {}) -- what it was then; the game only loads them once

types.AglList.load:after(function(file)
    table.insert(files, file)
end)

game.onUnload(putBack) -- examples/graphics does both
```

The game has to start again for another `romfs/`, a layout that was made (`ui.onLayout`, the first `ui.onMap`), a list the
page did not have when it was built, and another mod. `mem.alloc` and `types.Class.new()` are not given back.

## Types

`acnh.types` has the save, NookKit's classes and every page, control, sequence and actor of main (over 1500 classes). A mod adds what
it found, also to one of them:

```lua
local types = require("@acnh").define({
    CharaMakeSeq = {
        fields = { mouths = "0xbc0 ObjArray<u32>" },
        methods = { enableGroup = "0x2ba7fe0 void(u32 group, u32 enable, u32 mode)" },
    },
})

types.CharaMakeSeq.enterAppear:after(function(seq)
    print(seq.name:text(), seq.player, #seq.mouths)
end)
```

A view's fields read and write the game's memory and its functions call the game. While the mod loads,
`types.Class.f:before(f)`, `:after(f)` and `:replace(f(original, ...))` hook a function; a virtual of a class with a known
vtable (every page, control and sequence) only for objects of exactly that class. `lib/struct.luau` starts with the whole grammar.
Arrays of the game count from 0, Luau tables from 1. A type is also for a single bit (`locked = "0x200 bit9"`), many (`had = "0x0 bit[15008]"`) and an
enum (`{ enum = "u32", values = { up = 0, down = 1 } }`, read and written as `"up"`): offsets, masks and addresses are
only in definitions.

What has a state machine, sequences, lists and players among them, has `seq:state()` (`"play"`), `seq:changeState("idle")` and
the functions of each state: `types.PocketMenuSeq.enterPlay`, `updatePlay` every frame and `exitPlay(seq, next)`. A sequence
is named after its page and has it in `seq.page`.

`acnh.actors("NpcActor")` are the villagers around (`npc.body.position[0]`; `acnh.cast(insect.states):state()`),
`types.PlayerActor` is a player of the world, `types.SaveMgr.instance()` a singleton, `player.other.ItemBaggage:items()` the
pockets, `player.other:hasCataloged(item)` and `:hasLearned(item:recipe())` what the player has had and can make,
`acnh.land().Museum:isDonated(item)`, `item:row().Price` what its row of the tables says, `acnh.cast(object)` a control, page or sequence as its own class.
`popup:commands()` is what a command popup (`CommandSelectSeq`) would show, `command:name()` its label in
the game's `ItemUIContextMenu` (`Wear`, `PutUnitIcon`: drop...),
`item:accessor()` knows how many stack. `list:items()` is a sead list as a Luau table; arrays of numbers have `values()`, `swap(values)` and `restore()`; parameter
tables `rowCount()`. `player:hold(slot, animated?)` takes a tool out of the pockets, `player:hold(nil)` puts it away. A string can be passed for a `SafeString*`, a player's number for a `PlayerIndex*`.

## Pages

`ui.pages.<Class>.onBuilt(f(page))`, while the mod loads; a class that does not exist is an error:

| | |
|---|---|
| `page.view`, `page.sequence` | Its view, its sequence after `onReady` |
| `page.panes.L_BtnOk_00`, `page:pane("/L_A/L_B")` | A control, as its own class |
| `page:onReady(f(sequence))`, `page:onUpdate(f(sequence))` | Its sequence is made; updates |
| `page:onFocus(f(control))`, `page:onDecide(f(control))` | Its buttons |
| `button:link(direction, target, line, last)` | A move from it focuses a button, or a line of a list |
| `page:key(button, hint, f(sequence, player))` | A button the page does not use (`"zr"`); `hint` is for the bar at the bottom, a text or a function of the sequence for it |
| `page:takeKey(button, hint, f)` | In place of what the page does with it, when it opens and there is a hint |
| `page:list(path)` | A scroll list the layout has and the game does not use |
| `list:setItems(count, selected)`, `list:setEnabled(on, mode)`, `list:relink()` | After `onReady` |
| `list:slots()`, `list:button(slot)` | Its buttons |
| `list:onItem(f(op, slot, item, from))` | `op` is `render`, `move` or `clear` |
| `list:onFocus(f(item))`, `list:onDecide(f(item))`, `list:onLeave(f(direction, line))` | `onLeave` returns a control |

`ui.onCommands(f(menu, commands))` is asked before a menu shows its commands for an item: it returns the one to do at once,
`false` for none or `nil` to show them, and what it leaves in `commands`, in that order, is what shows.
`ui.command(like, text)` is another that does what `like` does, `ui.chosenCommand(popup)` tells them apart. `ui.useItem(pocket, slot, choose(commands))` does one of those of an item in the
pockets, when it can be done now. `ui.openPockets(page, f(sequence))` opens the pockets over a page, `f` once they close. `sequence:requestState(name)` goes to a state as the game's do.

`ui.onLayout("LMapMini", f(layout))` edits a layout of the game as it is made: `layout:copy(name, newName, part?)` is another
pane like one there, drawn just before it, as another part's if given (`LMapIconPlayerS`). What it returns can be changed
(`visible`, `size`, `scale`, `translate`...). The pages that have it get a pane of that name.
`control:find(name)` is what is drawn in a control (a `PartsCtrl`), at any depth: a `Pane` with `visible`, `alpha`,
`translate`, `size`, `moveTo(x, y)`, `resize(scale)` and `tint(red, green, blue)`.

```lua
ui.onLayout("LMapMini", function(layout)
    local pin = layout:copy("L_MapIconPlayer_00", "L_MyPin_00")
    pin.visible = false
end)
```

A part that fades in (its `N_InOut_00` starts at alpha 0) is not seen until its control is in:
`page:pane("/L_MapMini_00/L_MyPin_00").inOutState:setIn(true)`.

`ui.texture("Layout_NpcIcon_cat23")` is the texture in that `Model/<name>.Nin_NX_NVN.zs` (the game's or a mod's), for
`pane:show(texture)`: nil while it loads, so ask again, or when there is none. It is never unloaded: not for hundreds.

`ui.onMap(f(corner))`: the marks to have on the island's map, the phone's or the one in the corner, while it shows.

```lua
local npcs = acnh.watch("NpcActor") -- acnh.actors looks at each actor there is: not for every frame

ui.onMap(function(corner)
    local marks = {}
    for _, npc in npcs() do
        table.insert(marks, { position = npc.body.position, color = { 58, 123, 213 } }) -- or texture = ui.texture(...), size = 44
    end
    return marks
end)
```

`MapCtrl` is a map: `map:toMap(npc.body.position)` is where that is on it, for `moveTo`.

The fields a page or sequence has beyond its base class are only known when a mod defines them.

## Editors

[luau-mod-template](https://github.com/acnhmodding/luau-mod-template) is a mod with all of this: VS Code and
[luau-lsp](https://github.com/JohnnyMorganz/luau-lsp) know its pages, panes, fields, calls and hooks; what `define` returns
they do not. For another editor or folder, copy `.luaurc` and `types/` next to your mods, add `types/globals.d.luau` to the
definition files and turn the new type solver on (the old one gives up on `acnh.types`) and strict mode, as it finds most.

A mod can have a `romfs/` next to `main.luau`. Its files need no ResourceSizeTable (one in it is ignored): the
runtime answers for their sizes when the game loads them (`games/acnh/resource_sizes.cpp`).

`games/acnh/types-3.0.3.luau` and the generated files in `types/acnh` are made by `tools/gen_types.py` from main and
[NookKit](https://github.com/acnhmodding/nookkit), whose addresses `acnh.luau` has and whose ways `ui.luau` follows.
`examples/acnh_mouth` is [acnh_mouth](https://github.com/crackheadakira/acnh_mouth) in Luau; its romfs is not here.

Test without a game: `cmake -S modkit -B build -G Ninja && ninja -C build && ctest --test-dir build`.
`-DMODKIT_SHARED=ON` makes a library for hosts that are not C++.
