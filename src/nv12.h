// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include "core.h"
#include <pthread.h>
#include <string.h>
#include <CoreVideo/CoreVideo.h>
#include <CoreMedia/CoreMedia.h>

// Single latest-frame mailbox. Only the consumer allocates replacement buffers.
// libobs owns both input planes until the callback returns.
typedef struct {
    pthread_mutex_t lock;
    CVPixelBufferPoolRef pool;
    CFDictionaryRef limit;
    CVPixelBufferRef writable;
    CMVideoFormatDescriptionRef description;
    uint32_t width, height;
    bool fresh;
    uint64_t received, overwritten;
} NVMailbox;

static void closeMailbox(NVMailbox *m) {
    // Called after disconnecting the video callback.
    if(m->writable) CVPixelBufferRelease(m->writable);
    if(m->pool) CVPixelBufferPoolRelease(m->pool);
    if(m->limit) CFRelease(m->limit);
    if(m->description) CFRelease(m->description);
    m->writable=NULL;m->pool=NULL;m->limit=NULL;m->description=NULL;m->fresh=false;
}
static CVPixelBufferRef spareBuffer(NVMailbox *m) {
    CVPixelBufferRef p=NULL;
    if(CVPixelBufferPoolCreatePixelBufferWithAuxAttributes(NULL,m->pool,m->limit,&p)!=kCVReturnSuccess)return NULL;
    CVBufferSetAttachment(p,kCVImageBufferYCbCrMatrixKey,kCVImageBufferYCbCrMatrix_ITU_R_709_2,kCVAttachmentMode_ShouldPropagate);
    CVBufferSetAttachment(p,kCVImageBufferColorPrimariesKey,kCVImageBufferColorPrimaries_ITU_R_709_2,kCVAttachmentMode_ShouldPropagate);
    CVBufferSetAttachment(p,kCVImageBufferTransferFunctionKey,kCVImageBufferTransferFunction_ITU_R_709_2,kCVAttachmentMode_ShouldPropagate);
    return p;
}
static bool openMailbox(NVMailbox *m, const struct video_output_info *i) {
    if(!i || i->format!=GP_NV12 || i->colorspace!=GP_709 || (i->range!=1 && i->range!=GP_FULL) ||
       i->width<16 || i->height<16 || i->width>1920 || i->height>1920 ||
       (i->width|i->height)&1 || i->width*i->height>1920*1080)return false;
    m->width=i->width;m->height=i->height;m->received=m->overwritten=0;m->fresh=false;
    int cap=5,w=i->width,h=i->height;
    int fmt=i->range==GP_FULL?kCVPixelFormatType_420YpCbCr8BiPlanarFullRange:kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange;
    CFNumberRef n=CFNumberCreate(NULL,kCFNumberIntType,&cap);
    const void *key=kCVPixelBufferPoolAllocationThresholdKey,*val=n;
    m->limit=CFDictionaryCreate(NULL,&key,&val,1,&kCFTypeDictionaryKeyCallBacks,&kCFTypeDictionaryValueCallBacks);
    CFRelease(n);
    const void *keys[]={kCVPixelBufferWidthKey,kCVPixelBufferHeightKey,kCVPixelBufferPixelFormatTypeKey};
    const void *values[]={CFNumberCreate(NULL,kCFNumberIntType,&w),CFNumberCreate(NULL,kCFNumberIntType,&h),
        CFNumberCreate(NULL,kCFNumberIntType,&fmt)};
    CFDictionaryRef attrs=CFDictionaryCreate(NULL,keys,values,3,&kCFTypeDictionaryKeyCallBacks,&kCFTypeDictionaryValueCallBacks);
    for(int k=0;k<3;k++)CFRelease(values[k]);
    CVReturn err=CVPixelBufferPoolCreate(NULL,NULL,attrs,&m->pool);CFRelease(attrs);
    if(err || !(m->writable=spareBuffer(m)) ||
       CMVideoFormatDescriptionCreateForImageBuffer(NULL,m->writable,&m->description)!=noErr){
        closeMailbox(m);return false;
    }
    return true;
}
static bool gpCopyNV(NVMailbox *m,struct video_data *f) {
    if(!f || !f->data[0] || !f->data[1] || f->linesize[0]<m->width ||
       f->linesize[1]<m->width || pthread_mutex_trylock(&m->lock))return false;
    bool copied=false;
    CVPixelBufferRef p=m->writable;
    if(p && !CVPixelBufferLockBaseAddress(p,0)){
        for(int plane=0;plane<2;plane++){
            uint8_t *dst=CVPixelBufferGetBaseAddressOfPlane(p,plane);
            size_t step=CVPixelBufferGetBytesPerRowOfPlane(p,plane),rows=m->height>>plane;
            if(step==m->width && f->linesize[plane]==step)memcpy(dst,f->data[plane],rows*step);
            else for(size_t y=0;y<rows;y++)memcpy(dst+y*step,f->data[plane]+y*f->linesize[plane],m->width);
        }
        CVPixelBufferUnlockBaseAddress(p,0);
        m->received++;m->overwritten+=m->fresh;m->fresh=true;copied=true;
    }
    pthread_mutex_unlock(&m->lock);
    return copied;
}
static inline void ingestNV(void *arg,struct video_data *f) {
    gpCopyNV(arg,f);
}
static CVPixelBufferRef takeNV(NVMailbox *m) {
    if(pthread_mutex_trylock(&m->lock))return NULL;
    bool ready=m->fresh;
    pthread_mutex_unlock(&m->lock);
    if(!ready)return NULL;
    CVPixelBufferRef next=spareBuffer(m);
    if(!next)return NULL;
    pthread_mutex_lock(&m->lock);
    CVPixelBufferRef out=m->writable;
    m->writable=next;m->fresh=false;
    pthread_mutex_unlock(&m->lock);
    return out;
}
