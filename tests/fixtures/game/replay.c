/* Headless libretro frontend. The only interface to the cart is the joypad
 * going in and the RGB565 video frames coming out. */
#include "libretro.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static unsigned button, frames;
static uint16_t screen[128][128];

static bool environment(unsigned cmd, void *data) {
    return cmd == RETRO_ENVIRONMENT_SET_PIXEL_FORMAT &&
           *(enum retro_pixel_format *)data == RETRO_PIXEL_FORMAT_RGB565;
}
static int16_t input(unsigned port, unsigned device, unsigned index, unsigned id) {
    return port == 0 && device == RETRO_DEVICE_JOYPAD && index == 0 && id == button;
}
static void poll_input(void) {}
static size_t audio(const int16_t *samples, size_t count) { (void)samples; return count; }
static void video(const void *pixels, unsigned w, unsigned h, size_t pitch) {
    if (!pixels || w != 128 || h != 128 || pitch < sizeof screen[0]) {
        fprintf(stderr, "Invalid video frame %u: %ux%u\n", frames, w, h);
        exit(1);
    }
    for (unsigned y = 0; y < h; ++y)
        memcpy(screen[y], (const char *)pixels + y * pitch, sizeof screen[y]);
    ++frames;
}
static void tick(unsigned key) {
    unsigned before = frames;
    button = key;
    retro_run();
    if (frames != before + 1) { fputs("Missing video callback\n", stderr); exit(1); }
}
static void pixel(int x, int y, uint16_t expected) {
    if (screen[y][x] != expected) {
        fprintf(stderr, "Frame %u pixel (%d,%d): expected %04x, got %04x\n",
                frames, x, y, expected, screen[y][x]);
        exit(1);
    }
}
static void scene(int player, int beacon, int score) {
    for (int x = 0; x < 128; ++x) {
        pixel(x, 64, x >= player && x < player+4 ? 0x2d7f :
                     x >= beacon && x < beacon+4 ? 0xff64 : 0x194a);
        pixel(x, 34, x >= 4 && x < 4+score ? 0x0726 : 0x194a);
    }
}
#define IDLE 255
static void play(void) {
    for (int i = 0; i < 8; ++i) tick(IDLE);
    scene(32, 48, 0);
    for (int x = 36; x <= 48; x += 4) {
        tick(RETRO_DEVICE_ID_JOYPAD_RIGHT);
        scene(x, x == 48 ? 96 : 48, x == 48);
    }
    tick(IDLE); scene(48, 96, 1);
    tick(RETRO_DEVICE_ID_JOYPAD_LEFT); scene(44, 96, 1);
    puts("Beacon run: initial scene, four right steps, pickup, release and left step passed.");
}
/* A 30 Hz cart can show the same image on consecutive video callbacks. */
static void ball(void) {
    for (int i = 0; i < 8; ++i) tick(IDLE);
    int prev = -1, dx = 2, turns = 0;
    for (int i = 0; i < 260; ++i) {
        tick(IDLE);
        int left = 0;
        while (left < 128 && screen[64][left] != 0xff64) ++left;
        int x = left + 3;
        if (x < 8 || x > 120) { fputs("Ball missing or out of bounds\n", stderr); exit(1); }
        for (int col = 0; col < 128; ++col)
            pixel(col, 64, col >= left && col <= x+3 ? 0xff64 : 0x194a);
        if (prev >= 0 && prev != x) {
            if (x != prev + dx) { fputs("Unexpected ball movement\n", stderr); exit(1); }
            if (x == 8 || x == 120) { dx = -dx; ++turns; }
        }
        prev = x;
    }
    if (turns < 2) { fputs("Did not bounce off both edges\n", stderr); exit(1); }
    puts("Ball crossed the screen and bounced off both edges.");
}
static void upstream(void) {
    for (int i = 0; i < 16; ++i) tick(IDLE);
    /* ld45.p8 draws sprite 48 at (0,52). Its top row starts with
     * five red pixels; the orange portion includes x=80. */
    pixel(0, 52, 0xf809); pixel(4, 52, 0xf809);
    pixel(5, 52, 0x0021); pixel(80, 52, 0xfd00);
    puts("Buzzsaw Cat: intro sprite pixels passed on frame 16.");
}
int main(int argc, char **argv) {
    if (argc != 3) return 2;
    alarm(30); /* Fail CI even if the cart stops yielding to the frontend. */
    struct retro_game_info game = {.path = argv[1]};
    retro_set_environment(environment);
    retro_set_video_refresh(video);
    retro_set_audio_sample_batch(audio);
    retro_set_input_poll(poll_input);
    retro_set_input_state(input);
    retro_init();
    if (!retro_load_game(&game)) return 1;
    struct retro_system_av_info av;
    retro_get_system_av_info(&av);
    if (!strcmp(argv[2], "game")) play();
    else if (!strcmp(argv[2], "ball")) ball();
    else if (!strcmp(argv[2], "upstream")) upstream();
    else if (!strcmp(argv[2], "fixedpoint")) {
        for (int i = 0; i < 8; ++i) tick(IDLE);
        for (int x = 1; x <= 8; ++x) pixel(x, 1, 0x0726);
        puts("Fixed point: all eight packaged probes rendered green.");
    } else return 2;
    retro_unload_game();
    retro_deinit();
    return 0;
}
