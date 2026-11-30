// The sizes of mods' resources. The game makes a heap for each resource it loads, of the size that
// System/Resource/ResourceSizeTable.srsizetable has for it (ResourceMgr, main+3e36e30; without an entry: its
// decompressed size and about 2 KB), and once it is loaded shrinks that heap to what was used (main+3e31dc0,
// sead::ExpHeap::adjust main+37c75d4). A mod's file can need more than the game's own, so the table's lookup answers
// with the most such a file can use. Nothing is written, and only files that load are read.
#include <cstring>
#include <mutex>
#include <string>
#include <unordered_map>

#include <nx/guest.h>
#include <nx/runtime.h>

#include "mods.h"
#include "nookkit.h"

namespace nx {

namespace {

// The start of game::ResourceSizeTable's lookup, bool(table, {s32 size; bool dlc}* out, sead::SafeString* name), up to
// the CRC32 of the name and the test for RSTC: main+3e3cad0 of 3.0.3, the only place it is in. Not in 1.0.0.
constexpr uint32_t kLookup[] = {
    0xa9bb7bfd, 0xa90167fa, 0xa9025ff8, 0xa90357f6, 0xa9044ff4, 0x910003fd, 0xf9400048, 0xaa0003f4, 0xaa0203e0,
    0xaa0203f5, 0xaa0103f3, 0xf9400d08, 0xd63f0100, 0xf94006a9, 0x39400128, 0x34000468, 0x9100052a, 0x12800009,
    0xd503201f, 0xd503201f, 0x1ac84129, 0x38401548, 0x35ffffc8, 0x2a2903e9, 0x39402288,
};

int64_t mod_file_size(const std::string& name) {
    static std::mutex lock;
    static std::unordered_map<std::string, int64_t> sizes;  // 0: no mod has it
    std::lock_guard lk(lock);
    auto [it, added] = sizes.try_emplace(name, 0);
    if (added) {
        std::string file = read_mod_file(name + ".zs");
        if (file.empty()) file = read_mod_file(name);
        if (!file.empty()) it->second = nookkit::resource_size(name, file);
    }
    return it->second;
}

void lookup(CPU& c, uint64_t address, Fn original, int) {
    struct Out {
        int32_t size;
        bool dlc;
    };
    auto* out = reinterpret_cast<Out*>(c.x[1]);
    const uint64_t string = c.x[2];
    call_past_detour(c, address, original);

    const bool found = c.x[0] & 1;
    const std::string name = *reinterpret_cast<const char* const*>(string + 8);
    // What the game gives a file without an entry is enough for all but models
    if (!found && name.compare(0, 6, "Model/") != 0) return;

    const int64_t size = mod_file_size(name);
    if (size == 0 || size > INT32_MAX || (found && size <= out->size)) return;
    if (!found) out->dlc = false;
    out->size = int32_t(size);
    c.x[0] = 1;
}

}  // namespace

void resource_sizes_install(const LoadedModule& main) {  // game.cpp
    if (romfs_mod_roots().empty()) return;

    for (size_t k = 0; k < main.info->func_count; k++) {
        const uint64_t offset = main.info->funcs[k].offset, at = main.base + offset;
        if (offset + sizeof kLookup > main.size) break;
        if (std::memcmp(reinterpret_cast<const void*>(at), kLookup, sizeof kLookup) != 0) continue;
        set_detour(at, lookup, 0);
        nookkit::resource_sizes_hooked = true;
        return;
    }
    log("acnh: the resource size lookup of this build not known: mods' files larger than the game's may not load");
}

}  // namespace nx
