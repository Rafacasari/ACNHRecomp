// NVN's types that its functions take, laid out as the game has them
#pragma once

#include <cstddef>
#include <cstdint>

namespace nx::nvn {

struct CopyRegion {
    int32_t x = 0, y = 0, z = 0;
    int32_t width = 0, height = 0, depth = 0;
};
static_assert(sizeof(CopyRegion) == 0x18);

struct BufferRange {
    uint64_t address;
    uint64_t size;
};

struct ShaderData {
    uint64_t code;
    uint64_t control;
};

struct MappingRequest {
    uint64_t physical_pool;  // 0: unmap
    uint64_t physical_offset;
    uint64_t virtual_offset;
    uint64_t size;
    uint32_t storage_class;
    uint32_t _pad_24;
};
static_assert(sizeof(MappingRequest) == 0x28);

// What ReportCounter has the GPU write
struct CounterData {
    uint64_t counter;
    uint64_t timestamp;
};
static_assert(sizeof(CounterData) == 0x10);

// ShaderData::control, as far as it is read
struct ShaderControlSection {
    uint32_t magic;  // 0x98761234
    uint8_t _unk_4[0x6f4];
    uint32_t program_size;
    uint32_t const_size;
    uint32_t const_offset;
    uint32_t code_size;
    uint32_t program_start;
    uint8_t _unk_70c[0x3c];
    uint32_t local_size[3];
    uint32_t shared_size;
};
static_assert(offsetof(ShaderControlSection, program_size) == 0x6f8);
static_assert(offsetof(ShaderControlSection, program_start) == 0x708);
static_assert(offsetof(ShaderControlSection, local_size) == 0x748);
static_assert(offsetof(ShaderControlSection, shared_size) == 0x754);

}  // namespace nx::nvn
