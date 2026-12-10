#import <UIKit/UIKit.h>
#import <stdlib.h>
#import <string.h>
#import "platform.h"
#import "FNVMetalView.h"

static __weak FNVMetalView *g_metal_view;
static int g_last_present_ok;

void fnv_ios_platform_attach(FNVMetalView *view) {
    g_metal_view = view;
    g_last_present_ok = 0;
}

int plat_init(void) {
    return g_metal_view != nil && ((CAMetalLayer *)g_metal_view.layer).device != nil;
}

void *plat_window(void) {
    return (__bridge void *)g_metal_view;
}

int plat_gpu_window(void) {
    return 0; /* Native Metal path; this platform does not request a Vulkan window. */
}

void plat_present(const uint32_t *bgra, int w, int h, int pitch_bytes) {
    FNVMetalView *view = g_metal_view;
    if (!view) {
        g_last_present_ok = 0;
        return;
    }
    g_last_present_ok = [view presentBGRA:bgra width:w height:h pitchBytes:pitch_bytes] ? 1 : 0;
}

int fnv_ios_platform_last_present_ok(void) {
    return g_last_present_ok;
}

int fnv_ios_run_present_test(void) {
    if (!plat_init()) return 0;
    const int width = 640, height = 360;
    uint32_t *frame = calloc((size_t)width * height, sizeof(uint32_t));
    if (!frame) return 0;

    static const uint8_t bars[8][3] = {
        {255,255,255}, {255,255,0}, {0,255,255}, {0,255,0},
        {255,0,255}, {255,0,0}, {0,0,255}, {20,20,20}
    };
    for (int y = 0; y < height; y++) {
        for (int x = 0; x < width; x++) {
            uint8_t r, g, b;
            if (y < 250) {
                int bar = (x * 8) / width;
                r = bars[bar][0]; g = bars[bar][1]; b = bars[bar][2];
                unsigned shade = (unsigned)(y < 180 ? 255 : 150);
                r = (uint8_t)((r * shade) / 255);
                g = (uint8_t)((g * shade) / 255);
                b = (uint8_t)((b * shade) / 255);
            } else {
                int checker = ((x / 24) ^ (y / 18)) & 1;
                r = checker ? 38 : 15;
                g = checker ? 110 : 32;
                b = checker ? 185 : 70;
            }
            frame[(size_t)y * width + x] =
                0xff000000u | ((uint32_t)r << 16) | ((uint32_t)g << 8) | b;
        }
    }

    plat_present(frame, width, height, width * 4);
    free(frame);
    return fnv_ios_platform_last_present_ok();
}

/* Native UIKit owns its event loop. These functions are conservative placeholders
 * until the iOS touch/controller/audio backends are wired to the game runtime. */
void plat_pump(void) {}
int plat_quit_requested(void) { return 0; }
int plat_pad(int index, PlatPad *out, uint32_t *packet) {
    (void)index; (void)out; (void)packet; return 0;
}
void plat_rumble(int index, uint16_t low, uint16_t high) { (void)index; (void)low; (void)high; }
void plat_pad_light(uint8_t r, uint8_t g, uint8_t b) { (void)r; (void)g; (void)b; }
void plat_pad_light_reset(void) {}
void plat_pad_triggers(const uint8_t param[120]) { (void)param; }
void plat_keys(uint8_t keys[256]) { memset(keys, 0, 256); }
int plat_next_char(void) { return -1; }
void plat_mouse(int32_t *dx, int32_t *dy, int32_t *dz, uint8_t buttons[8]) {
    if (dx) *dx = 0;
    if (dy) *dy = 0;
    if (dz) *dz = 0;
    if (buttons) memset(buttons, 0, 8);
}
int plat_audio_open(PlatAudioFill fill) { (void)fill; return 0; }
