// SPDX-License-Identifier: GPL-2.0-or-later
#include "../src/nv12.h"
#include <assert.h>
#include <stdio.h>
#include <time.h>
static NVMailbox m={.lock=PTHREAD_MUTEX_INITIALIZER};
static uint8_t y[2048*1080],uv[2048*540];
int main(void) {
    struct video_output_info in={"nv",GP_NV12,60,1,1920,1080,8,GP_709,1};
    struct video_data frame={.data={y,uv},.linesize={2048,2048}};
    memset(y,99,sizeof y);memset(uv,120,sizeof uv);
    struct video_scale_info dst={0};
    assert(plan(&in,&dst,HD)==2 && plan(&in,&dst,HD60)==1);
    assert(openMailbox(&m,&in));
    frame.linesize[1]=2;ingestNV(&m,&frame);assert(!takeNV(&m));frame.linesize[1]=2048;
    pthread_mutex_lock(&m.lock);ingestNV(&m,&frame);pthread_mutex_unlock(&m.lock);
    assert(!m.received);
    ingestNV(&m,&frame);y[0]=55;ingestNV(&m,&frame);
    CVPixelBufferRef p=takeNV(&m);assert(p && m.overwritten==1 && !takeNV(&m));
    assert(CVPixelBufferGetPixelFormatType(p)==kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange);
    CVPixelBufferLockBaseAddress(p,kCVPixelBufferLock_ReadOnly);
    assert(*(uint8_t*)CVPixelBufferGetBaseAddressOfPlane(p,0)==55);
    for(int i=0;i<2;i++)assert(((uint8_t*)CVPixelBufferGetBaseAddressOfPlane(p,i))[
        CVPixelBufferGetBytesPerRowOfPlane(p,i)*((1080>>i)-1)+1919]==(i?120:99));
    CVPixelBufferUnlockBaseAddress(p,kCVPixelBufferLock_ReadOnly);CVPixelBufferRelease(p);
    CVPixelBufferRef held[4];
    for(int i=0;i<4;i++){ingestNV(&m,&frame);held[i]=takeNV(&m);assert(held[i]);}
    ingestNV(&m,&frame);assert(!takeNV(&m));
    for(int i=0;i<4;i++)CVPixelBufferRelease(held[i]);
    uint64_t start=clock_gettime_nsec_np(CLOCK_MONOTONIC);
    for(int i=0;i<300;i++){
        ingestNV(&m,&frame);p=takeNV(&m);assert(p);CVPixelBufferRelease(p);
    }
    printf("NV12 1080p copy + swap, mean %.3f ms (no renderer)\n",(clock_gettime_nsec_np(CLOCK_MONOTONIC)-start)/3e8);
    closeMailbox(&m);
    in.colorspace=4;assert(!openMailbox(&m,&in));in.colorspace=GP_709;
    in.width=1921;assert(!openMailbox(&m,&in));in.width=1920;
    in.format=GP_BGRA;assert(!openMailbox(&m,&in));in.format=GP_NV12;
    in.range=GP_FULL;assert(openMailbox(&m,&in));
    assert(CVPixelBufferGetPixelFormatType(m.writable)==kCVPixelFormatType_420YpCbCr8BiPlanarFullRange);
    closeMailbox(&m);puts("PASS NV12");
}
