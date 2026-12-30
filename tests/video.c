// SPDX-License-Identifier: GPL-2.0-or-later
#include "../src/frames.h"
#include "../src/nv12.h"
#include <assert.h>
#include <stdio.h>
#include <unistd.h>
#include <stdatomic.h>
#include <dlfcn.h>
#include <time.h>
struct video_frame {uint8_t *data[8]; uint32_t linesize[8];};
extern int video_output_open(video_t **,struct video_output_info *);
extern void video_output_close(video_t *);
extern bool video_output_connect2(video_t *,const struct video_scale_info *,uint32_t,video_cb,void *);
extern bool video_output_disconnect2(video_t *,video_cb,void *);
extern bool video_output_lock_frame(video_t *,struct video_frame *,int,uint64_t);
extern void video_output_unlock_frame(video_t *);
static _Atomic int received;
static NVMailbox nv={.lock=PTHREAD_MUTEX_INITIALIZER};
static Slot buffer={.lock=PTHREAD_MUTEX_INITIALIZER};
static void reference(void *p,struct video_data *f){
    (void)p; assert(f->data[0] && f->data[1]);assert(f->data[0][0]==180);atomic_fetch_add(&received,1);
}
static void run(int w,int h,int fps,int n,enum GPMode mode){
    video_t *v=NULL;
    struct video_output_info info={"synthetic",GP_NV12,fps,1,w,h,8,GP_709,1};
    assert(!video_output_open(&v,&info));
    struct video_scale_info small={0};
    uint32_t d=plan(video_output_get_info(v),&small,mode);
    bool native=(mode==HD60 || mode==HD);
    if(native){
        assert(openMailbox(&nv,&info));
        small=(struct video_scale_info){info.format,info.width,info.height,info.range,info.colorspace};
    }
    assert(d==((mode==FullRate || mode==HD60) ? 1u : (unsigned)fps/(fluid(mode) ? 30 : 10)));
    resetSlot(&buffer,small);
    atomic_store(&received,0);
    assert(video_output_connect2(v,NULL,1,reference,NULL));
    assert(video_output_connect2(v,&small,d,native?ingestNV:ingest,native?(void*)&nv:(void*)&buffer));
    uint64_t start=clock_gettime_nsec_np(CLOCK_MONOTONIC);
    for(int i=0;i<n;i++){
        struct video_frame raw={0};
        assert(video_output_lock_frame(v,&raw,1,start+1000000000ULL*i/fps));
        memset(raw.data[0],180,raw.linesize[0]*h);memset(raw.data[1],128,raw.linesize[1]*h/2);
        // Move a luma bar while retaining the known top-left reference pixel.
        for(int row=h/4;row<3*h/4;row++)
            memset(raw.data[0]+row*raw.linesize[0]+(i*11)%(w-32),48,32);
        video_output_unlock_frame(v);
        uint64_t target=start+1000000000ULL*(i+1)/fps;
        uint64_t t=clock_gettime_nsec_np(CLOCK_MONOTONIC);
        if(target>t)usleep((useconds_t)((target-t)/1000));
    }
    for(int i=0;i<100 && atomic_load(&received)<n;i++)usleep(5000);
    assert(video_output_disconnect2(v,native?ingestNV:ingest,native?(void*)&nv:(void*)&buffer));
    assert(video_output_disconnect2(v,reference,NULL));
    if(native){
        printf("Direct NV12 %dx%d @%d: output %d/%d, preview %llu/%d, queue %u\n",w,h,fps,atomic_load(&received),n,nv.received,n/(int)d,video_output_get_skipped_frames(v));
        assert(atomic_load(&received)==n && nv.received==n/d && !video_output_get_skipped_frames(v));
        CVPixelBufferRef im=takeNV(&nv);assert(im);CVPixelBufferRelease(im);
        closeMailbox(&nv);video_output_close(v);return;
    }
    printf("NV12 %dx%d @%d -> BGRA %ux%u | principal: %d/%d, miniatura: %llu/%d, fila: %u, pixel: %u,%u,%u\n",w,h,fps,small.width,small.height,atomic_load(&received),n,buffer.received,n/(int)d,video_output_get_skipped_frames(v),buffer.bytes[0],buffer.bytes[1],buffer.bytes[2]);
    assert(atomic_load(&received)==n && buffer.received==n/d && buffer.bytes[0]>145 && buffer.bytes[2]<220);
    assert(!video_output_get_skipped_frames(v));
    video_output_close(v);
}
extern bool obs_startup(const char *,const char *,void *);
extern void obs_shutdown(void);
extern int obs_open_module(void **,const char *,const char *);
extern bool obs_init_module(void *);
int main(void) {
    setbuf(stdout,NULL);
    assert(obs_get_version()>>24==33);
    void *handle=dlopen("./GryphonPreview.plugin/Contents/MacOS/GryphonPreview",RTLD_NOW|RTLD_LOCAL);
    if(!handle){fprintf(stderr,"%s\n",dlerror());return 2;}
    uint32_t (*ver)(void)=dlsym(handle,"obs_module_ver");
    assert(ver && ver()==0x21000003 && dlsym(handle,"obs_module_load") && dlsym(handle,"obs_module_set_pointer"));
    printf("OBS %x, plugin %x carregado por dlopen\n",obs_get_version(),ver());
    struct video_scale_info v={0};
    struct video_output_info i={"test",GP_NV12,60000,1001,1920,1080,8,GP_709,1};
    assert(plan(&i,&v,Light)==6 && v.width==640 && v.height==360);
    assert(plan(&i,&v,Smooth)==2 && v.width==640 && v.height==360);
    assert(plan(&i,&v,HD)==2 && v.width==1280 && v.height==720); assert(!plan(&i,&v,Off));assert(plan(&i,&v,FullRate)==1);
    i.fps_num=24000; assert(plan(&i,&v,Smooth)==1);
    i.fps_num=120000; assert(plan(&i,&v,Smooth)==4);
    i.colorspace=4; assert(!plan(&i,&v,Smooth));
    assert(!plan(&i,&v,Light));i.colorspace=2;i.fps_den=0;assert(!plan(&i,&v,Light));
    Counts c={0}; assert(accumulate(&c,(Counts){100,3,1},(Counts){220,7,2}));
    assert(c.total==120 && c.lag==4 && c.skipped==1);
    assert(!accumulate(&c,(Counts){300,3,1},(Counts){10,0,0}));
    assert(!accumulate(&c,(Counts){1,3,1},(Counts){12,16,2}));
    assert(obs_startup("pt-BR", NULL, NULL));
    void *mod=NULL;
    int rc=obs_open_module(&mod,"./GryphonPreview.plugin/Contents/MacOS/GryphonPreview","./GryphonPreview.plugin/Contents/Resources");
    printf("obs_open_module rc=%d\n",rc);
    assert(rc==0 && mod && obs_init_module(mod));
    for (int j=0;j<5;j++) {
        enum GPMode m=j==4 ? HD60 : j==3 ? HD : j==2 ? FullRate : j ? Smooth : Light;
        run(1920,1080,60,180,m);run(1080,1920,60,60,m);run(1280,720,30,30,m);
    }
    obs_shutdown();
    puts("PASS");
}
