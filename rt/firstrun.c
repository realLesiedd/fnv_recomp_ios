/* First-run setup normally done by FalloutNVLauncher.exe: copy Fallout_default.ini to
 * My Games\FalloutNV\Fallout.ini and build FalloutPrefs.ini from a quality preset,
 * naming our adapter so the game does not hand off to the launcher. */
#define _GNU_SOURCE
#include "rt.h"
#include <string.h>
#include <strings.h>
#include <sys/stat.h>
#include <unistd.h>

static char *slurp(const char *p, long *n) {
  FILE *f = fopen(p, "rb");
  if (!f) return NULL;
  fseek(f, 0, SEEK_END); *n = ftell(f); fseek(f, 0, SEEK_SET);
  char *b = malloc(*n + 1); *n = fread(b, 1, *n, f); b[*n] = 0; fclose(f);
  return b;
}

/* set key=value inside [section] of an INI held in a growable buffer */
static char *ini_set(char *s, const char *sect, const char *key, const char *val) {
  char hdr[128]; snprintf(hdr, sizeof hdr, "[%s]", sect);
  char *sec = rt_strcasestr(s, hdr);
  char line[512]; snprintf(line, sizeof line, "%s=%s", key, val);
  size_t n = strlen(s);
  if (!sec) {
    char *o = malloc(n + strlen(hdr) + strlen(line) + 8);
    sprintf(o, "%s\r\n%s\r\n%s\r\n", s, hdr, line);
    free(s); return o;
  }
  char *end = strchr(sec + 1, '['); if (!end) end = s + n;
  size_t kl = strlen(key);
  for (char *p = strchr(sec, '\n'); p && p < end; p = strchr(p + 1, '\n')) {
    char *l = p + 1;
    if (!strncasecmp(l, key, kl) && l[kl] == '=') {
      char *le = strpbrk(l, "\r\n"); if (!le) le = s + n;
      char *o = malloc(n + strlen(line) + 1);
      size_t pre = l - s;
      memcpy(o, s, pre); strcpy(o + pre, line); strcat(o, le);
      free(s); return o;
    }
  }
  char *after = strchr(sec, '\n'); after = after ? after + 1 : s + n;
  char *o = malloc(n + strlen(line) + 4);
  size_t pre = after - s;
  memcpy(o, s, pre); o[pre] = 0; strcat(o, line); strcat(o, "\r\n"); strcat(o, after);
  free(s); return o;
}

static void mkdirs(const char *path) {
  char p[1200]; snprintf(p, sizeof p, "%s", path);
  for (char *q = p + 1; *q; q++) if (*q == '/') { *q = 0; mkdir(p, 0755); *q = '/'; }
  mkdir(p, 0755);
}

/* every key=value of the preset file src into the INI buffer b */
static char *apply_preset(char *b, const char *src) {
  long n;
  char *pre = slurp(src, &n);
  if (!pre) { rt_log("settings: %s is missing", src); return b; }
  char sect[128] = "";
  for (char *l = strtok(pre, "\r\n"); l; l = strtok(NULL, "\r\n")) {
    if (l[0] == '[') { char *e = strchr(l, ']'); if (e) { *e = 0; snprintf(sect, sizeof sect, "%s", l + 1); } continue; }
    char *eq = strchr(l, '=');
    if (!eq || !sect[0] || l[0] == ';') continue;
    *eq = 0;
    b = ini_set(b, sect, l, eq + 1);
  }
  free(pre);
  return b;
}

/* Quality: the game's own VeryHigh preset (full-resolution textures, 15x anisotropic filtering, the longest object,
   tree, terrain and grass distances, high shadows and water) without its multisampling, which this port does not
   render. Applied to an existing FalloutPrefs.ini once per SETTINGS_VERSION, so changes made later in the game's
   settings menu stay. */
#define SETTINGS_VERSION "3" /* 3: 4K, chosen once; Settings > Display > Resolution changes it (resolution.c) */
static char *quality(char *b, const char *game_dir) {
  char src[1200];
  snprintf(src, sizeof src, "%s/VeryHigh.ini", game_dir);
  b = apply_preset(b, src);
  b = ini_set(b, "Display", "iSize W", "3840");
  b = ini_set(b, "Display", "iSize H", "2160");
  b = ini_set(b, "Display", "iMultiSample", "1");
  b = ini_set(b, "Display", "iWaterMultisamples", "1");
  b = ini_set(b, "Display", "bTransparencyMultisampling", "0");
  b = ini_set(b, "fnv_recomp", "iSettingsVersion", SETTINGS_VERSION);
  return b;
}

/* The port's own settings, in FalloutPrefs.ini [fnv_recomp] (the game ignores the section). Each is written with
   its default when missing, so it can be found and changed there. */
static const struct { const char *key, *def; } g_own[] = {
  {"iPerfOverlay", "0"},       /* performance overlay: 0 off, 1 basic, 2 detailed (osd.c; Settings > Display) */
  {"iFrameCap", "60"},         /* frame-rate cap: 30 or 60 (osd.c; Settings > Display) */
  {"iAdaptiveTriggers", "1"},  /* DualSense adaptive triggers: 0 off, 1 on (dualsense.c; Settings > Controls) */
  {"iTriggerStrength", "2"},   /* adaptive trigger strength: 0 light, 1 medium, 2 strong, 3 max (dualsense.c) */
  {"iLightBar", "1"},          /* DualSense light bar shows health: 0 off, 1 on (dualsense.c; Settings > Controls) */
  {"iFastLocks", "1"},         /* critical sections take the lock without a system call when it is free: 0 uses host mutexes (kernel32.c) */
  {"iFastClock", "1"},         /* the game's clocks read the processor's cycle counter: 0 asks the system each time (kernel32.c) */
  {"iFastMath", "1"},          /* native versions of the game's hottest maths routines: 0 runs the originals (fastmath.c) */
  {"iProfiler", "1"},          /* main-thread profile in fnv.log every 5 seconds: 0 off (prof.c) */
  {"iObjectDistance", "0"},    /* how far objects, actors and items are drawn: 0 full (VeryHigh), 1 reduced (High), 2 short (Medium) */
  {"iRenderThread", "1"},      /* a second thread carries out the game's draw calls: 0 off, 1 on (d3d9.c) */
  {"iSkipHiddenWater", "1"},   /* do not redraw the scene for water reflections while no water is on screen: 0 always redraws (d3d9.c) */
  {"iWaterReflections", "1"},  /* what water reflects: 0 everything in full detail (VeryHigh), 1 simple (the game's default), 2 nothing */
  {"iShadows", "0"},           /* shadow detail: 0 full (VeryHigh), 1 reduced (the game's High values), 2 off; applied at launch */
  {"iPerformanceMode", "0"},   /* 0 keeps the VeryHigh distances, grass and shadows; 2 applies the game's High values for them at launch */
  {"bDebugMenu", "0"},         /* debug rows in Settings > Controls: 0 hidden, 1 shown (options.c) */
  {"bAudioVolumeLog", "0"},    /* volume callers and the six sliders: 0 off, 1 on (dsound.c, dshow.c) */
  {"bSyncCheck", "0"},         /* compare the fast D3D state sync with a full walk: 0 off, 1 on (hostd3d9.cpp) */
  {"iFrameBudget", "0"},       /* five-second all-frame timing breakdown in fnv.log: 0 off, 1 on (hostd3d9.cpp) */
};

static void prefs_path(char *out, size_t n) {
  snprintf(out, n, "%s/Documents/My Games/FalloutNV/FalloutPrefs.ini", g_user_dir);
}

/* an integer setting from [fnv_recomp], or def */
int rt_setting_int(const char *key, int def) {
  char path[1200]; long n;
  prefs_path(path, sizeof path);
  char *b = slurp(path, &n);
  if (!b) return def;
  int v = def;
  char *sec = rt_strcasestr(b, "[fnv_recomp]");
  if (sec) {
    char *end = strchr(sec + 1, '['); if (!end) end = b + n;
    size_t kl = strlen(key);
    for (char *p = strchr(sec, '\n'); p && p < end; p = strchr(p + 1, '\n'))
      if (!strncasecmp(p + 1, key, kl) && p[1 + kl] == '=') { v = atoi(p + 2 + kl); break; }
  }
  free(b);
  return v;
}

/* set key=value in [sect] of FalloutPrefs.ini */
void rt_prefs_set(const char *sect, const char *key, const char *val) {
  char path[1200]; long n;
  prefs_path(path, sizeof path);
  char *b = slurp(path, &n);
  if (!b) return;
  b = ini_set(b, sect, key, val);
  FILE *f = fopen(path, "wb"); if (f) { fputs(b, f); fclose(f); }
  free(b);
}

static void own_settings(void) {
  char path[1200]; long n;
  prefs_path(path, sizeof path);
  char *b = slurp(path, &n);
  if (!b) return;
  int changed = 0;
  for (unsigned i = 0; i < sizeof g_own / sizeof *g_own; i++) {
    char k[128]; snprintf(k, sizeof k, "%s=", g_own[i].key);
    if (!rt_strcasestr(b, k)) { b = ini_set(b, "fnv_recomp", g_own[i].key, g_own[i].def); changed = 1; }
  }
  if (changed) { FILE *f = fopen(path, "wb"); if (f) { fputs(b, f); fclose(f); } }
  free(b);
}

/* Game settings the port keeps at a fixed value on every launch, whatever Fallout.ini says.
   bUseMultiThreadedFaceGen: with FaceGen on the task thread, loading a save can deadlock in three game threads:
   the main thread builds a face (GetOrCreateFaceGenModel) holding one lock (0x11C5CF0) and waits for the FaceGen
   lock (0x11D5A9C); BSTaskManagerThread holds that and waits for a spinlock while freeing memory; and
   BackgroundCloneThread holds the spinlock and waits for the first lock. Reproduced 3 of 3 with a user's Primm save;
   with this off the same save loaded every time. */
static const struct { const char *sect, *key, *val; } g_fixed[] = {
  {"BackgroundLoad", "bUseMultiThreadedFaceGen", "0"},
};
static void fixed_settings(const char *ini) {
  long n;
  char *b = slurp(ini, &n);
  if (!b) return;
  int changed = 0;
  for (size_t i = 0; i < sizeof g_fixed / sizeof *g_fixed; i++) {
    char want[200];
    snprintf(want, sizeof want, "%s=%s", g_fixed[i].key, g_fixed[i].val);
    if (rt_strcasestr(b, want)) continue;
    b = ini_set(b, g_fixed[i].sect, g_fixed[i].key, g_fixed[i].val);
    rt_log("settings: Fallout.ini [%s] %s set to %s", g_fixed[i].sect, g_fixed[i].key, g_fixed[i].val);
    changed = 1;
  }
  if (changed) { FILE *f = fopen(ini, "wb"); if (f) { fputs(b, f); fclose(f); } }
  free(b);
}

/* The keys of the optional lower-workload profile (off by default; see performance_settings): only the
   distance, grass and shadow groups. Resolution, textures, filtering and everything else are never touched. */
static int performance_key(const char *section, const char *key) {
  if (!strcasecmp(section, "LOD"))
    return !strcasecmp(key, "fLODFadeOutMultActors") ||
           !strcasecmp(key, "fLODFadeOutMultItems") ||
           !strcasecmp(key, "fLODFadeOutMultObjects");
  if (!strcasecmp(section, "Grass"))
    return !strcasecmp(key, "fGrassStartFadeDistance") ||
           !strcasecmp(key, "iMinGrassSize");
  if (!strcasecmp(section, "TerrainManager"))
    return !strcasecmp(key, "fBlockLoadDistance") ||
           !strcasecmp(key, "fBlockLoadDistanceLow") ||
           !strcasecmp(key, "fSplitDistanceMult") ||
           !strcasecmp(key, "fTreeLoadDistance");
  if (!strcasecmp(section, "Display"))
    return !strcasecmp(key, "bDrawShadows") ||
           !strcasecmp(key, "iActorShadowCountInt") ||
           !strcasecmp(key, "iActorShadowCountExt") ||
           !strcasecmp(key, "iShadowMapResolution") ||
           !strcasecmp(key, "iShadowFilter");
  return 0;
}

static char *apply_performance_keys(char *b, const char *preset, int *applied) {
  long n;
  /* GOG ships some presets in lower case and the PS5 drive can be case-sensitive: try both spellings */
  char src[1200], low[64];
  snprintf(low, sizeof low, "%s", preset);
  for (char *q = low; *q; q++) if (*q >= 'A' && *q <= 'Z') *q += 32;
  snprintf(src, sizeof src, "%s/%s.ini", g_game_dir, preset);
  if (access(src, R_OK)) snprintf(src, sizeof src, "%s/%s.ini", g_game_dir, low);
  char *pre = slurp(src, &n);
  if (!pre) {
    rt_log("performance profile: %s is missing; keeping current display settings", src);
    return b;
  }
  char section[128] = "";
  for (char *line = strtok(pre, "\r\n"); line; line = strtok(NULL, "\r\n")) {
    if (line[0] == '[') {
      char *end = strchr(line, ']');
      if (end) { *end = 0; snprintf(section, sizeof section, "%s", line + 1); }
      continue;
    }
    char *eq = strchr(line, '=');
    if (!eq || !section[0] || line[0] == ';') continue;
    *eq = 0;
    if (performance_key(section, line)) {
      b = ini_set(b, section, line, eq + 1);
      ++*applied;
    }
  }
  free(pre);
  return b;
}

/* Runs after own_settings(). [fnv_recomp] iPerformanceMode:
     0 (default)  nothing is touched: the VeryHigh distances, grass and shadows stay.
     1            what v48 and v49 wrote by default, never a player's choice (there was no menu for it). Those
                  builds had already lowered the keys above to the High values, so put the VeryHigh values back
                  once and store 0.
     2            opt-in: apply the High values for those keys at every launch. Going back to 0 by hand leaves
                  the values as they are; a Settings menu row that switches both ways is a roadmap item. */
static void performance_settings(void) {
  if (getenv("FNV_PRESET")) return;
  int mode = rt_setting_int("iPerformanceMode", 0);
  if (mode != 1 && mode != 2) return;
  char prefs[1200];
  prefs_path(prefs, sizeof prefs);
  long n;
  char *b = slurp(prefs, &n);
  if (!b) return;
  int applied = 0;
  b = apply_performance_keys(b, mode == 2 ? "High" : "VeryHigh", &applied);
  if (mode == 1) b = ini_set(b, "fnv_recomp", "iPerformanceMode", "0");
  FILE *f = fopen(prefs, "wb");
  if (f) { fputs(b, f); fclose(f); }
  if (mode == 1)
    rt_log("performance profile: now off by default; %d VeryHigh distance, grass and shadow settings restored", applied);
  else
    rt_log("performance profile: High distance, grass and shadow settings applied (%d keys); resolution and textures untouched", applied);
  free(b);
}

/* [fnv_recomp] iShadows: the shadow detail, applied to [Display] at launch whenever it differs from what was
   last applied (iShadowsApplied), so changing it back to 0 restores the full values.
     0  full: the VeryHigh preset's values (6 actor shadows indoors and out, 1024 shadow maps, fade from 1000)
     1  reduced: the High preset's values (4 indoors, 2 outdoors, 512 shadow maps, fade from 460)
     2  off
   Shadows draw the shadowed actors a second time, and shadow processing is in every busy PS5 profile. This is the
   first step of a quality switch the player controls; nothing changes unless iShadows is set. */
static void shadow_settings(void) {
  if (getenv("FNV_PRESET")) return;
  int want = rt_setting_int("iShadows", 0), have = rt_setting_int("iShadowsApplied", 0);
  if (want < 0 || want > 2) want = 0;
  if (want == have) { if (want) rt_log("shadows: %s (iShadows=%d)", want == 1 ? "reduced" : "off", want); return; }
  static const char *const keys[6] = {"bDrawShadows", "iActorShadowCountInt", "iActorShadowCountExt",
                                      "iShadowMapResolution", "iShadowFilter", "fShadowLODStartFade"};
  static const char *const vals[3][6] = {{"1", "6", "6", "1024", "2", "1000.0000"},
                                         {"1", "4", "2", "512", "2", "460.0000"},
                                         {"0", "0", "0", "512", "2", "460.0000"}};
  char prefs[1200], num[8];
  prefs_path(prefs, sizeof prefs);
  long n;
  char *b = slurp(prefs, &n);
  if (!b) return;
  for (int k = 0; k < 6; k++) b = ini_set(b, "Display", keys[k], vals[want][k]);
  snprintf(num, sizeof num, "%d", want);
  b = ini_set(b, "fnv_recomp", "iShadowsApplied", num);
  FILE *f = fopen(prefs, "wb");
  if (f) { fputs(b, f); fclose(f); }
  free(b);
  rt_log("shadows: set to %s (iShadows=%d; 0 full, 1 reduced, 2 off)", want == 0 ? "full" : want == 1 ? "reduced" : "off", want);
}

/* [fnv_recomp] iObjectDistance: how far away objects, actors and loose items stop being drawn, and where specular
   and light detail fade. Same scheme as iShadows: applied when it differs from iObjectDistanceApplied, 0 restores.
     0  full: VeryHigh (fade multipliers 15 / 15 / 15)
     1  reduced: the High preset (actors 6, objects 7.5, items 4.5)
     2  short: the Medium preset (2.5 / 2.5 / 3.5)
   Terrain, trees, grass, textures and resolution are not touched. */
static void distance_settings(void) {
  if (getenv("FNV_PRESET")) return;
  int want = rt_setting_int("iObjectDistance", 0), have = rt_setting_int("iObjectDistanceApplied", 0);
  if (want < 0 || want > 2) want = 0;
  static const char *const name[3] = {"full", "reduced", "short"};
  if (want == have) { if (want) rt_log("object distance: %s (iObjectDistance=%d)", name[want], want); return; }
  static const struct { const char *sect, *key, *v[3]; } k[5] = {
    {"LOD", "fLODFadeOutMultActors", {"15.0000", "6.0000", "2.5000"}},
    {"LOD", "fLODFadeOutMultObjects", {"15.0000", "7.5000", "2.5000"}},
    {"LOD", "fLODFadeOutMultItems", {"15.0000", "4.5000", "3.5000"}},
    {"Display", "fSpecularLODStartFade", {"2000.0000", "1000.0000", "500.0000"}},
    {"Display", "fLightLODStartFade", {"3500.0000", "2500.0000", "1000.0000"}},
  };
  char prefs[1200], num[8];
  prefs_path(prefs, sizeof prefs);
  long n;
  char *b = slurp(prefs, &n);
  if (!b) return;
  for (int i = 0; i < 5; i++) b = ini_set(b, k[i].sect, k[i].key, k[i].v[want]);
  snprintf(num, sizeof num, "%d", want);
  b = ini_set(b, "fnv_recomp", "iObjectDistanceApplied", num);
  FILE *f = fopen(prefs, "wb");
  if (f) { fputs(b, f); fclose(f); }
  free(b);
  rt_log("object distance: set to %s (iObjectDistance=%d; 0 full, 1 reduced, 2 short)", name[want], want);
}

/* [fnv_recomp] iWaterReflections: the v58 PS5 log shows a busy view of 4,650 draws sends 1,750 of them (1.15 million
   triangles) to one 1024x1024 target: the scene drawn a second time for the water reflection, because the VeryHigh
   preset forces full-detail reflections. Same scheme as iShadows (applied when it differs from
   iWaterReflectionsApplied; 0 restores).
     0  full: everything reflected in full detail (VeryHigh)
     1  simple: the game's own default, low-detail reflections chosen automatically
     2  off: water reflects nothing */
static void water_settings(void) {
  if (getenv("FNV_PRESET")) return;
  int want = rt_setting_int("iWaterReflections", 1), have = rt_setting_int("iWaterReflectionsApplied", 0);
  if (want < 0 || want > 2) want = 1;
  static const char *const name[3] = {"full", "simple", "off"};
  if (want == have) { if (want) rt_log("water reflections: %s (iWaterReflections=%d)", name[want], want); return; }
  static const struct { const char *key, *v[3]; } k[4] = {
    {"bUseWaterReflections", {"1", "1", "0"}},
    {"bForceHighDetailReflections", {"1", "0", "0"}},
    {"bAutoWaterSilhouetteReflections", {"0", "1", "1"}},
    {"bReflectExplosions", {"1", "0", "0"}},
  };
  char prefs[1200], num[8];
  prefs_path(prefs, sizeof prefs);
  long n;
  char *b = slurp(prefs, &n);
  if (!b) return;
  for (int i = 0; i < 4; i++) b = ini_set(b, "Water", k[i].key, k[i].v[want]);
  snprintf(num, sizeof num, "%d", want);
  b = ini_set(b, "fnv_recomp", "iWaterReflectionsApplied", num);
  FILE *f = fopen(prefs, "wb");
  if (f) { fputs(b, f); fclose(f); }
  free(b);
  rt_log("water reflections: set to %s (iWaterReflections=%d; 0 full, 1 simple, 2 off)", name[want], want);
}

void rt_first_run(void) {
  char dir[1100], ini[1200], prefs[1200], src[1200];
  snprintf(dir, sizeof dir, "%s/Documents/My Games/FalloutNV", g_user_dir);
  snprintf(ini, sizeof ini, "%s/Fallout.ini", dir);
  snprintf(prefs, sizeof prefs, "%s/FalloutPrefs.ini", dir);
  mkdirs(dir);
  long n;
  if (access(ini, F_OK) != 0) {
    snprintf(src, sizeof src, "%s/Fallout_default.ini", g_game_dir);
    char *b = slurp(src, &n);
    if (b) { FILE *f = fopen(ini, "wb"); if (f) { fwrite(b, 1, n, f); fclose(f); } free(b); rt_log("first run: created Fallout.ini"); }
    else rt_log("first run: %s is missing - is the game folder complete?", src);
  }
  fixed_settings(ini);
  if (access(prefs, F_OK) != 0) {
    const char *preset = getenv("FNV_PRESET") ? getenv("FNV_PRESET") : "VeryHigh";
    snprintf(src, sizeof src, "%s/%s.ini", g_game_dir, preset);
    char *b = slurp(src, &n);
    if (!b) b = strdup("[Display]\r\n");
    if (!getenv("FNV_PRESET")) b = quality(b, g_game_dir);
    b = ini_set(b, "Display", "sD3DDevice", "\"NVIDIA GeForce 8800 GT (fnv_recomp)\"");
    if (getenv("FNV_PRESET")) { /* tests: the old 720p */
      b = ini_set(b, "Display", "iSize W", "1280");
      b = ini_set(b, "Display", "iSize H", "720");
    }
    b = ini_set(b, "Display", "bFull Screen", "0");
    FILE *f = fopen(prefs, "wb"); if (f) { fputs(b, f); fclose(f); }
    free(b);
    rt_log("first run: created FalloutPrefs.ini from %s.ini", preset);
  } else if (!getenv("FNV_PRESET")) {
    char *b = slurp(prefs, &n);
    char *m = b ? rt_strcasestr(b, "iSettingsVersion=") : NULL;
    if (b && (!m || strncmp(m + 17, SETTINGS_VERSION, strlen(SETTINGS_VERSION)) != 0)) {
      b = quality(b, g_game_dir);
      FILE *f = fopen(prefs, "wb"); if (f) { fputs(b, f); fclose(f); }
      rt_log("settings: FalloutPrefs.ini raised to the VeryHigh preset (textures, filtering, draw distances) at 3840x2160");
    }
    free(b);
  }
  own_settings();
  performance_settings();
  shadow_settings();
  distance_settings();
  water_settings();
}
