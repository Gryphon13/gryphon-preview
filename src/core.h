// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include "obs33.h"
#include <math.h>
enum GPMode {Native, Light, Off, Compare, Smooth, FullRate, HD, HD60};
static inline bool fluid(enum GPMode m){return m==Smooth || m==FullRate || m==HD || m==HD60;}
static const enum GPMode sequence[] = { Native, Light, Off, Off, Light, Native };
static inline const char *mode_name(enum GPMode mode) {
    return ((const char *[]){"OBS","Leve","Sem prévia","Comparar","Fluida 30 FPS","Teste 60 FPS","HD 30 FPS","HD 60 FPS"})[mode];
}
typedef struct { uint32_t total, lag, skipped; } Counts;
static inline bool accumulate(Counts *out, Counts a, Counts b) {
    if (b.total<=a.total || b.lag<a.lag || b.skipped<a.skipped || b.lag-a.lag>b.total-a.total) return false;
    out->total+=b.total-a.total; out->lag+=b.lag-a.lag; out->skipped+=b.skipped-a.skipped;
    return true;
}
// Scale the longer edge to at most 1280 for HD or 640 otherwise. Avoid odd dimensions and padding surprises.
static inline uint32_t plan(const struct video_output_info *i, struct video_scale_info *out, enum GPMode mode) {
    if (mode!=Light && !fluid(mode)) return 0;
    if (!i || !i->fps_den || !i->fps_num || i->height<16 || i->width<16 ||
        i->width>16384 || i->height>16384 || i->colorspace>=4) return 0;
    double factor=fmin(1.0,(mode==HD ? 1280.0 : 640.0)/fmax(i->width,i->height));
    *out=(struct video_scale_info){GP_BGRA, (uint32_t)(i->width*factor/2+0.5)*2,
        (uint32_t)(i->height*factor/2+0.5)*2, GP_FULL, GP_709};
    if(out->width<16 || out->height<16) return 0;
    return (uint32_t)ceil((double)i->fps_num/i->fps_den/((mode==FullRate || mode==HD60) ? 60.0 : fluid(mode) ? 30.0 : 10.0));
}
