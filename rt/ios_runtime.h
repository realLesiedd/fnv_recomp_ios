#pragma once

#ifdef __cplusplus
extern "C" {
#endif

enum {
  FNV_IOS_RUNTIME_IDLE = 0,
  FNV_IOS_RUNTIME_RUNNING = 1,
  FNV_IOS_RUNTIME_STOPPED = 2,
};

/* Start the one-shot game runtime on a worker thread using app-container paths. */
int fnv_ios_runtime_start(const char *game_dir, const char *user_dir);
int fnv_ios_runtime_state(void);
int fnv_ios_runtime_exit_code(void);
void fnv_ios_runtime_request_stop(void);
void fnv_ios_runtime_mark_exited(int code);

#ifdef __cplusplus
}
#endif
