// SPDX-License-Identifier: GPL-2.0-or-later
#import "../src/delivery.h"
#include <assert.h>
#include <stdio.h>

@interface GPTestReceiver : NSObject
@property BOOL ready;
@property uint64_t count;
@property int latest;
@property unsigned flushes;
@end
@implementation GPTestReceiver
- (void)flushWithRemovalOfDisplayedImage:(BOOL)remove completionHandler:(void (^)(void))handler {
    assert(!NSThread.isMainThread && !remove && !handler);
    self.flushes++;
}
- (BOOL)isReadyForMoreMediaData {return self.ready;}
- (void)enqueueSampleBuffer:(CMSampleBufferRef)sample {
    assert(!NSThread.isMainThread);
    CVPixelBufferRef p=CMSampleBufferGetImageBuffer(sample);
    assert(CVPixelBufferGetWidth(p)==1920 && CVPixelBufferGetHeight(p)==1080);
    assert(!CVPixelBufferLockBaseAddress(p,kCVPixelBufferLock_ReadOnly));
    self.latest=*(uint8_t*)CVPixelBufferGetBaseAddressOfPlane(p,0);
    CVPixelBufferUnlockBaseAddress(p,kCVPixelBufferLock_ReadOnly);
    self.count++;
}
@end

static NVMailbox m={.lock=PTHREAD_MUTEX_INITIALIZER};
static GPDelivery d;
static uint8_t y[1920*1080],uv[1920*540];
int main(void) { @autoreleasepool {
    struct video_output_info in={"test",GP_NV12,60,1,1920,1080,8,GP_709,1};
    struct video_data f={.data={y,uv},.linesize={1920,1920}};
    GPTestReceiver *sink=[GPTestReceiver new];
    for(int loop=0;loop<4;loop++){
        assert(openMailbox(&m,&in));
        gpBegin(&d,&m,(AVSampleBufferVideoRenderer *)(id)sink);
        sink.ready=YES;
        dispatch_suspend(d.queue);
        for(int k=1;k<=64;k++){y[0]=k;gpReceive(&d,&f);}
        assert(d.merged==63 && d.sent==0 && d.pending);
        dispatch_resume(d.queue);
        GPStats a=gpSnapshot(&d,true);
        assert(a.pace.sent==1 && sink.latest==64 && d.sent==1 && m.overwritten==63);
        gpVisibility(&d,true);
        gpReceive(&d,&f);assert(d.hiddenInputs==1 && !d.pending);
        gpVisibility(&d,false);
        sink.ready=NO;gpReceive(&d,&f);
        assert(gpSnapshot(&d,false).busy==1 && d.sent==1);
        uint64_t before=m.received;
        gpReceive(&d,&f);gpSnapshot(&d,false);
        assert(m.received==before && d.backpressure);
        unsigned prior=sink.flushes;
        dispatch_async(d.queue,^{
            uint64_t t=d.blockedSince;
            assert(!gpCanSubmit(&d,t+499999999ULL) && sink.flushes==prior);
            assert(!gpCanSubmit(&d,t+500000000ULL) && sink.flushes==prior+1);
        });
        assert(gpSnapshot(&d,true).flushes==1);
        dispatch_async(d.queue,^{assert(!gpCanSubmit(&d,d.blockedSince+900000000ULL));});
        assert(gpSnapshot(&d,false).flushes==0 && sink.flushes==prior+1);
        sink.ready=YES;gpReceive(&d,&f);
        assert(!gpSnapshot(&d,false).pace.sent && !d.backpressure);
        y[0]=89;gpReceive(&d,&f);
        assert(gpSnapshot(&d,false).pace.sent==1 && sink.latest==89);
        gpReceive(&d,&f);
        gpEnd(&d);assert(!d.queue && !d.renderer && !d.pending);
        closeMailbox(&m);
    }
    puts("PASS: bounded 1080p delivery, newest frame, backpressure, occlusion, resets and shutdown");
}}
