// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#import <AVFoundation/AVFoundation.h>
#include <stdatomic.h>
#include <time.h>
#include "nv12.h"
#include "pacing.h"

// Retain the renderer on the main thread for the whole attachment. Only the
// serial consumer touches it for HD60. Never dispatch back to AppKit here.
static bool gpEnqueue(AVSampleBufferVideoRenderer *renderer,NVMailbox *m,CVPixelBufferRef image) {
    CMSampleTimingInfo t={kCMTimeInvalid,CMClockGetTime(CMClockGetHostTimeClock()),kCMTimeInvalid};
    CMSampleBufferRef sample=NULL;
    if(CMSampleBufferCreateReadyWithImageBuffer(NULL,image,m->description,&t,&sample)!=noErr)return false;
    CFArrayRef entries=CMSampleBufferGetSampleAttachmentsArray(sample,true);
    if(!entries || !CFArrayGetCount(entries)){CFRelease(sample);return false;}
    CFDictionarySetValue((CFMutableDictionaryRef)CFArrayGetValueAtIndex(entries,0),
                         kCMSampleAttachmentKey_DisplayImmediately,kCFBooleanTrue);
    [renderer enqueueSampleBuffer:sample];
    CFRelease(sample);
    return true;
}

typedef struct {
    GPPacing pace;
    uint64_t busy, failed, unavailable, flushes;
} GPStats;
typedef struct {
    NVMailbox *box;
    dispatch_queue_t queue;
    AVSampleBufferVideoRenderer *renderer;
    atomic_bool pending, hidden, resetGap, backpressure;
    // Serial queue only. Recording boundaries must not restart the retry budget.
    uint64_t blockedSince;
    bool retried;
    atomic_uint_fast64_t sent, hiddenInputs, merged;
    // Only accessed on queue, including snapshots at recording boundaries.
    GPStats stats;
} GPDelivery;

// Only flush our own preview renderer, once per prolonged blockage.
// The OBS callback never waits for the display or calls AVFoundation.
static bool gpCanSubmit(GPDelivery *d,uint64_t ns) {
    if(d->renderer.readyForMoreMediaData){
        d->blockedSince=0;d->retried=false;
        if(atomic_exchange(&d->backpressure,false))return false;
        return true;
    }
    d->stats.busy++;
    atomic_store(&d->backpressure,true);
    if(!d->blockedSince)d->blockedSince=ns;
    if(!d->retried && ns-d->blockedSince>=500000000ULL){
        d->retried=true;
        d->stats.flushes++;
        [d->renderer flushWithRemovalOfDisplayedImage:NO completionHandler:nil];
    }
    return false;
}
static void gpDrain(void *ctx) {
    GPDelivery *d=ctx;
    // Permit at most one more wakeup while this submission is in flight.
    atomic_store(&d->pending,false);
    if(atomic_load(&d->hidden))return;
    @autoreleasepool {
        if(!gpCanSubmit(d,clock_gettime_nsec_np(CLOCK_MONOTONIC)))return;
        CVPixelBufferRef image=takeNV(d->box);
        if(!image){d->stats.unavailable++;return;}
        bool sent=gpEnqueue(d->renderer,d->box,image);
        CVPixelBufferRelease(image);
        if(!sent){d->stats.failed++;return;}
        if(atomic_exchange(&d->resetGap,false))d->stats.pace.previous=0;
        gpSubmitted(&d->stats.pace,clock_gettime_nsec_np(CLOCK_MONOTONIC));
        atomic_fetch_add(&d->sent,1);
    }
}

static void gpReceive(void *ctx,struct video_data *f) {
    GPDelivery *d=ctx;
    if(atomic_load(&d->hidden)){atomic_fetch_add(&d->hiddenInputs,1);return;}
    // While blocked, wake the consumer to check readiness without copying
    // another 3 MB per tick. Discard the pre-stall image on recovery.
    if(!atomic_load(&d->backpressure) && !gpCopyNV(d->box,f))return;
    if(atomic_exchange(&d->pending,true)){atomic_fetch_add(&d->merged,1);return;}
    dispatch_async_f(d->queue,d,gpDrain);
}
static void gpBegin(GPDelivery *d,NVMailbox *m,AVSampleBufferVideoRenderer *renderer) {
    d->box=m;
    d->renderer=renderer;
    d->queue=dispatch_queue_create("br.com.gryphonstudio.preview.nv12",
         dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL,QOS_CLASS_USER_INITIATED,0));
    d->stats=(GPStats){0};
    d->backpressure=false;d->blockedSince=0;d->retried=false;
    d->pending=false;d->hidden=false;d->resetGap=false;
    d->sent=0;d->hiddenInputs=0;d->merged=0;
}
static void gpVisibility(GPDelivery *d,bool hidden) {
    if(atomic_exchange(&d->hidden,hidden)!=hidden)d->resetGap=true;
}
static GPStats gpSnapshot(GPDelivery *d,bool reset) {
    __block GPStats s;
    dispatch_sync(d->queue,^{
        s=d->stats;
        if(reset)d->stats=(GPStats){0};
    });
    return s;
}
// Disconnect the producer first. Drain before releasing renderer, layer or pool.
static void gpEnd(GPDelivery *d) {
    d->hidden=true;
    dispatch_sync(d->queue,^{});
    d->renderer=nil;d->queue=nil;d->box=NULL;
}
