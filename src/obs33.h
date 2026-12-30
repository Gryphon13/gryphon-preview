// SPDX-License-Identifier: GPL-2.0-or-later
// Public C ABI subset, pinned to obsproject/obs-studio tag 33.0.3.
// libobs/media-io/video-io.h, obs.h and frontend/api/obs-frontend-api.h.
// No private Qt objects or private OBS structure offsets.
#pragma once
#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>
enum { GP_LOG_INFO=300, GP_BGRA=7, GP_NV12=2, GP_FULL=2, GP_709=2 };
typedef struct video_output video_t;
struct video_data {uint8_t *data[8]; uint32_t linesize[8]; uint64_t timestamp;};
struct video_scale_info {int format; uint32_t width, height; int range, colorspace;};
struct video_output_info {const char *name; int format; uint32_t fps_num, fps_den, width, height; size_t cache_size; int colorspace, range;};
typedef void (*video_cb)(void *, struct video_data *);
extern uint32_t obs_get_version(void);
extern video_t *obs_get_video(void);
extern const struct video_output_info *video_output_get_info(const video_t *);
extern uint32_t obs_get_total_frames(void), obs_get_lagged_frames(void), video_output_get_skipped_frames(const video_t *);
extern void obs_add_raw_video_callback2(const struct video_scale_info *, uint32_t, video_cb, void *);
extern void obs_remove_raw_video_callback(video_cb, void *);
extern void blog(int, const char *, ...) __attribute__((format(printf,2,3)));
extern bool obs_frontend_preview_program_mode_active(void), obs_frontend_preview_enabled(void);
extern bool obs_frontend_recording_active(void), obs_frontend_streaming_active(void), obs_frontend_recording_paused(void);
extern void obs_frontend_set_preview_enabled(bool);
extern void obs_frontend_add_tools_menu_item(const char *,void (*)(void *),void *);
extern void obs_frontend_add_event_callback(void (*)(int,void *),void *);
extern void obs_frontend_remove_event_callback(void (*)(int,void *),void *);
enum { GP_LIVE_START=0, GP_LIVE_STARTED=1, GP_LIVE_STOPPED=3, GP_REC_START=5, GP_REC_STOPPING=6, GP_REC_STOP=7, GP_SCENE=8,
       GP_COLLECTION=13, GP_PROFILE=15, GP_EXIT=17, GP_STUDIO=22, GP_STUDIO_OFF=23, GP_CLEANUP=25, GP_LOADED=26, GP_PROFILE_CHANGING=35, GP_COLLECTION_CHANGING=34,
       GP_PAUSE=27, GP_SHUTDOWN=36 };
extern void *obs_frontend_get_main_window_handle(void);
extern char *obs_frontend_get_current_profile(void);
extern void bfree(void *);
