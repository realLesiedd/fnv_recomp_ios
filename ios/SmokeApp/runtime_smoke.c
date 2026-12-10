#include "rt.h"

/* Test image size only; no generated game image or game code is linked here. */
const u32 g_image_size = 0x10000u;

/* The allocator logs only failure diagnostics. Keep the smoke app self-contained. */
void rt_log(const char *fmt, ...) { (void)fmt; }

int fnv_runtime_vm_smoke(void) {
    mem_init();

    const u32 allocation_size = 0x20000u;
    const u32 address = vm_alloc(0, allocation_size, 0x3000u, 4u);
    if (!address) return 1;

    M32(address) = 0x46564E31u;
    if (M32(address) != 0x46564E31u) return 2;

    u32 base = 0, alloc_base = 0, size = 0, state = 0;
    if (!vm_query(address, &base, &alloc_base, &size, &state)) return 3;
    if (state != 0x1000u || alloc_base != address || size < allocation_size) return 4;

    if (!vm_free(address, 0, 0x8000u)) return 5;

    base = alloc_base = size = state = 0;
    if (!vm_query(address, &base, &alloc_base, &size, &state)) return 6;
    if (state != 0x10000u || alloc_base != 0) return 7;

    return 0;
}
