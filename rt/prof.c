#ifdef FNV_IOS
/* Signal-based host-PC sampling relies on x86 ucontext register layouts.
 * Keep the runtime's profiling hooks link-compatible but disabled on iOS. */
void prof_slow_frame(double frame_ms) { (void)frame_ms; }
void rt_prof_start(void) {}
#else
/* Sampling profiler: iOS disables signal-based PC sampling; iOS smoke/runtime builds retain frame timing. */
#ifdef FNV_IOS
void prof_slow_frame(double frame_ms) { (void)frame_ms; }
void rt_prof_start(void) {}
#else
/* Built-in sampling profiler for the game's main thread (thread 0), so a log from the console says where its time
 * goes. A helper thread interrupts thread 0 about 200 times a second (SIGUSR1); the handler only stores the
 * interrupted program counter. Every five seconds the samples are sorted into four groups and logged:
 *
 *   game code   the recompiled game (gen/, between the lowest and highest f_ function)
 *   port        the rest of the app before gen/ in the link: this runtime, including the Direct3D 9 layer
 *   libraries   what is linked after gen/: DXVK, RADV, SDL, FFmpeg, libc++ (on Linux: the shared libraries)
 *   system      the console's own modules (libkernel, libc): system calls and waiting
 *
 * with the hottest game functions by guest address, and the hottest places in the other groups as offsets from the
 * start of the app (on PS5 those are addresses in build-ps5/llvm-pie.elf; system ones are absolute). Groups are told
 * apart by address alone (no symbol lookup, which on the console fails for most addresses).
 * [fnv_recomp] iProfiler=0 in FalloutPrefs.ini turns it off. */
#define _GNU_SOURCE
#include "rt.h"
#include "loader.h"
#include <signal.h>
#include <pthread.h>
#include <string.h>
#include <stdlib.h>
#include <time.h>
#ifdef __PROSPERO__
#include <ps5platform/context.h>
#else
#include <ucontext.h>
#endif

int rt_thread_handle(int t, pthread_t *out); /* main.c */
int rt_setting_int(const char *key, int def); /* firstrun.c */

#define RING 4096
static volatile u64 g_ring[RING];
static volatile u64 g_ring_from[RING]; /* for a sample outside the app: the nearest return address into the app, or 0 */
static volatile u32 g_wr;
static u64 g_app_lo, g_app_hi;

static void on_prof(int sig, siginfo_t *si, void *ucv) {
  (void)sig; (void)si;
  ucontext_t *uc = ucv;
#ifdef __PROSPERO__
  u64 pc = uc->uc_mcontext.mc_rip;
#else
  u64 pc = uc->uc_mcontext.gregs[REG_RIP];
#endif
  u32 w = g_wr;
  g_ring[w & (RING - 1)] = pc;
  /* A sample in a system library says nothing about who called it. Those functions are small leaves, so the
     caller's return address is within a few words of the stack pointer: take the first one that points into the
     app. The words read are this thread's own stack. */
  u64 from = 0;
#ifdef __PROSPERO__
  if (g_app_hi && (pc < g_app_lo || pc >= g_app_hi)) {
    const u64 *sp = (const u64 *)(uc->uc_mcontext.mc_rsp & ~7ull);
    for (int k = 0; k < 12; k++) if (sp[k] >= g_app_lo && sp[k] < g_app_hi) { from = sp[k]; break; }
  }
#endif
  g_ring_from[w & (RING - 1)] = from;
  __atomic_store_n(&g_wr, w + 1, __ATOMIC_RELEASE);
}

/* the f_ functions by host address, to name the guest function a sample fell in */
static struct fn { u64 host; u32 guest; } *g_fns;
static u32 g_nfns;
static u64 g_gen_lo, g_gen_hi;
static int cmp_fn(const void *a, const void *b) {
  u64 x = ((const struct fn *)a)->host, y = ((const struct fn *)b)->host;
  return x < y ? -1 : x > y;
}
static u32 guest_of(u64 pc) {
  u32 lo = 0, hi = g_nfns;
  while (hi - lo > 1) { u32 m = (lo + hi) / 2; if (g_fns[m].host <= pc) lo = m; else hi = m; }
  return g_fns[lo].guest;
}

/* small counting tables for the "top" lists */
#define TOPN 2048
typedef struct { u64 key; u32 n; } Slot;
static void count(Slot *t, u64 key) {
  for (u32 h = (u32)((key * 0x9E3779B97F4A7C15ull) >> 54) & (TOPN - 1), k = 0; k < TOPN; k++, h = (h + 1) & (TOPN - 1)) {
    if (t[h].key == key) { t[h].n++; return; }
    if (!t[h].n) { t[h].key = key; t[h].n = 1; return; }
  }
}
static int top(const Slot *t, int want, int *idx) {
  int got = 0;
  for (int i = 0; i < TOPN; i++) {
    if (!t[i].n) continue;
    int j;
    if (got < want) j = got++;
    else if (t[i].n > t[idx[want - 1]].n) j = want - 1;
    else continue;
    idx[j] = i;
    while (j > 0 && t[idx[j - 1]].n < t[idx[j]].n) { int x = idx[j - 1]; idx[j - 1] = idx[j]; idx[j] = x; j--; }
  }
  return got;
}

#ifdef __PROSPERO__
extern char __dso_handle[], __init_array_start[];
#define APP_LO ((u64)__dso_handle)
#define APP_HI ((u64)__init_array_start)
#else
extern char __executable_start[], etext[];
#define APP_LO ((u64)__executable_start)
#define APP_HI ((u64)etext)
#endif

static void log_top(const char *what, const Slot *t, u32 total, int game_names) {
  int idx[24], k = top(t, game_names ? 24 : 12, idx);
  if (game_names) {
    for (int i = 0; i < k; i++) {
      u32 guest = (u32)t[idx[i]].key;
      u32 lo = 0, hi = g_func_count;
      while (lo < hi) { u32 m = (lo + hi) / 2; if (g_func_addr[m] < guest) lo = m + 1; else hi = m; }
      int found = lo < g_func_count && g_func_addr[lo] == guest;
      const char *symbol = found ? g_func_symbol[lo] : "";
      const char *source = found ? g_func_source[lo] : "";
      rt_log("prof: %s: %08x %.1f%%(%u) source=%s symbol=%s%s", what, guest,
             100.0 * t[idx[i]].n / total, t[idx[i]].n,
             source[0] ? source : "<missing>",
             symbol[0] ? symbol : "<missing>",
             found ? "" : " metadata_lookup=miss");
    }
    return;
  }
  char b[700];
  int o = snprintf(b, sizeof b, "prof: %s:", what);
  for (int i = 0; i < k && o < (int)sizeof b - 40; i++)
    o += snprintf(b + o, sizeof b - o, " %llx %.1f%%(%u)", (unsigned long long)t[idx[i]].key,
                  100.0 * t[idx[i]].n / total, t[idx[i]].n);
  rt_log("%s", b);
}

/* What the main thread was doing during the frame that just ended slow: the last samples (one every 5 ms), by
   group, with the game functions and the port and system-caller places they fell in. Called from the slow-frame
   report on the main thread. */
void prof_slow_frame(double frame_ms) {
  if (!g_fns || !g_app_hi) return;
  static Slot game[TOPN], other[TOPN];
  memset(game, 0, sizeof game); memset(other, 0, sizeof other);
  u32 wr = __atomic_load_n(&g_wr, __ATOMIC_ACQUIRE), want = (u32)(frame_ms / 5.0) + 1, n = 0, ng = 0, ns = 0;
  if (want > 400) want = 400;
  if (want > wr) want = wr;
  for (u32 k = 1; k <= want; k++) {
    u64 pc = g_ring[(wr - k) & (RING - 1)], from = g_ring_from[(wr - k) & (RING - 1)];
    n++;
    if (pc >= g_gen_lo && pc < g_gen_hi) { ng++; count(game, guest_of(pc)); }
    else if (pc >= g_app_lo && pc < g_app_hi) count(other, (pc - g_app_lo) & ~0x3Full);
    else { ns++; if (from) count(other, (from - g_app_lo) & ~0x3Full); }
  }
  if (n < 4) return;
  char b[160];
  snprintf(b, sizeof b, "slow frame, %u samples: game code %u, system %u; game code top (guest function)", n, ng, ns);
  log_top(b, game, n, 1);
  log_top("slow frame: port, library and system-caller top (offset in app)", other, n, 0);
}

static void *prof_main(void *arg) {
  (void)arg;
  pthread_t main_th;
  while (!rt_thread_handle(0, &main_th)) { struct timespec d = {0, 50000000}; nanosleep(&d, NULL); }
  const u64 app_lo = APP_LO, app_hi = APP_HI;
  enum { GAME, PORT, LIBS, SYS, NGROUP };
  static const char *names[NGROUP] = {"game code", "port runtime", "DXVK/driver/libraries", "system (incl. waiting)"};
  static Slot game[TOPN], port[TOPN], libs[TOPN], sys[TOPN], sysfrom[TOPN];
  g_app_lo = app_lo; g_app_hi = app_hi;
  u32 n[NGROUP] = {0}, total = 0, rd = __atomic_load_n(&g_wr, __ATOMIC_ACQUIRE);
  struct timespec t0;
  clock_gettime(CLOCK_MONOTONIC, &t0);
  for (;;) {
    struct timespec d = {0, 5000000};
    nanosleep(&d, NULL);
    pthread_kill(main_th, SIGUSR1);
    u32 wr = __atomic_load_n(&g_wr, __ATOMIC_ACQUIRE);
    if (wr - rd > RING) rd = wr - RING;
    for (; rd != wr; rd++) {
      u64 pc = g_ring[rd & (RING - 1)];
      total++;
      if (pc >= g_gen_lo && pc < g_gen_hi) { n[GAME]++; count(game, guest_of(pc)); }
      else if (pc >= app_lo && pc < g_gen_lo) { n[PORT]++; count(port, (pc - app_lo) & ~0x3Full); }
      else if (pc >= g_gen_hi && pc < app_hi) { n[LIBS]++; count(libs, (pc - app_lo) & ~0x3Full); }
      else {
        n[SYS]++; count(sys, pc & ~0x3Full);
        u64 from = g_ring_from[rd & (RING - 1)];
        if (from) count(sysfrom, (from - app_lo) & ~0x3Full);
      }
    }
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    double el = (t.tv_sec - t0.tv_sec) + (t.tv_nsec - t0.tv_nsec) / 1e9;
    if (el < 5 || !total) continue;
    char b[400];
    int o = snprintf(b, sizeof b, "prof: main thread, %.0f s, %u samples:", el, total);
    for (int g = 0; g < NGROUP; g++) o += snprintf(b + o, sizeof b - o, "%s %s %.1f%%", g ? "," : "", names[g], 100.0 * n[g] / total);
    rt_log("%s", b);
    log_top("game code top (guest function)", game, total, 1);
    log_top("port top (offset in app)", port, total, 0);
    log_top("libraries top (offset in app)", libs, total, 0);
    log_top("system top (address)", sys, total, 0);
    log_top("system called from (offset in app)", sysfrom, total, 0);
    memset(game, 0, sizeof game); memset(port, 0, sizeof port); memset(libs, 0, sizeof libs); memset(sys, 0, sizeof sys); memset(sysfrom, 0, sizeof sysfrom);
    memset(n, 0, sizeof n); total = 0; t0 = t;
  }
  return NULL;
}

void rt_prof_start(void) {
  if (getenv("FNV_PROF") ? !atoi(getenv("FNV_PROF")) : !rt_setting_int("iProfiler", 1)) return;
  g_nfns = g_func_count;
  g_fns = malloc(g_nfns * sizeof *g_fns);
  if (!g_fns || !g_nfns) return;
  for (u32 i = 0; i < g_nfns; i++) { g_fns[i].host = (u64)g_func_ptr[i]; g_fns[i].guest = g_func_addr[i]; }
  qsort(g_fns, g_nfns, sizeof *g_fns, cmp_fn);
  g_gen_lo = g_fns[0].host;
  g_gen_hi = g_fns[g_nfns - 1].host + 0x1000;
  struct sigaction sa = {0};
  sa.sa_sigaction = on_prof;
  sa.sa_flags = SA_SIGINFO | SA_RESTART;
  sigaction(SIGUSR1, &sa, NULL);
  pthread_t th;
  pthread_attr_t at;
  pthread_attr_init(&at);
  pthread_attr_setstacksize(&at, 256 << 10);
  if (pthread_create(&th, &at, prof_main, NULL) == 0) pthread_detach(th);
  pthread_attr_destroy(&at);
  rt_log("profiler: sampling the main thread about 200 times a second; a summary every 5 seconds (iProfiler=0 turns it off)");
}

#endif /* FNV_IOS */

#endif /* FNV_IOS */
