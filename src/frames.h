// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include "core.h"
#include <pthread.h>
#include <string.h>
// Single slot, no frame queue. The video thread never waits for AppKit.
typedef struct {
    pthread_mutex_t lock;
    uint32_t width, height;
    uint64_t received;
    bool fresh;
    uint8_t bytes[1280*1280*4];
} Slot;
static inline void resetSlot(Slot *s, struct video_scale_info v) {
    pthread_mutex_lock(&s->lock);
    s->width=v.width; s->height=v.height; s->received=0; s->fresh=false;
    pthread_mutex_unlock(&s->lock);
}
static void ingest(void *arg,struct video_data *f) {
    Slot *s=arg;
    if(!f || !f->data[0] || pthread_mutex_trylock(&s->lock)) return;
    size_t row=(size_t)s->width*4;
    if(row && row<=5120 && s->height && s->height<=1280 && f->linesize[0]>=row) {
        for(size_t y=0; y<s->height; y++)
            memcpy(s->bytes+y*row,f->data[0]+y*f->linesize[0],row);
        s->fresh=true; s->received++;
    }
    pthread_mutex_unlock(&s->lock);
}
