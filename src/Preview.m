// SPDX-License-Identifier: GPL-2.0-or-later
#import <AppKit/AppKit.h>
#import <QuartzCore/QuartzCore.h>
#include "frames.h"
#define LOG(...) blog(GP_LOG_INFO, "[GryphonPreview] " __VA_ARGS__)
static Slot slot={.lock=PTHREAD_MUTEX_INITIALIZER};
static NSPanel *panel;
static NSImageView *view;
static NSTimer *timer;
static CADisplayLink *displayLink;
static uint64_t drawn;
static double previewStart;
static NSString *report;
static NSPanel *resultsWindow;
static bool pendingReport, exiting;
#ifdef GP_MOCK
static int presentations;
#endif
static void presentReport(void) {
    if(!pendingReport || !report || exiting || obs_frontend_streaming_active())return;
    pendingReport=false;
#ifdef GP_MOCK
    presentations++;
#else
    // Non-modal. Don't block the OBS recording-stopped callback.
    if(!resultsWindow) {
        resultsWindow=[[NSPanel alloc] initWithContentRect:NSMakeRect(0,0,510,212)
            styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable
            backing:NSBackingStoreBuffered defer:NO];
        resultsWindow.title=@"Gryphon Preview  ·  Resultado da comparação";
        resultsWindow.releasedWhenClosed=NO;
        resultsWindow.floatingPanel=YES;
        resultsWindow.hidesOnDeactivate=YES;
        [resultsWindow center];
    }
    NSTextField *label=[NSTextField wrappingLabelWithString:report];
    label.frame=NSMakeRect(22,18,466,170);
    label.font=[NSFont monospacedDigitSystemFontOfSize:14 weight:NSFontWeightRegular];
    label.selectable=YES;
    for(NSView *child in [resultsWindow.contentView.subviews copy]) [child removeFromSuperview];
    [resultsWindow.contentView addSubview:label];
    [resultsWindow orderFront:nil];
    LOG("Janela de resultado solicitada após a gravação.");
#endif
}
static enum GPMode choice=Native, current=Native;
static bool active, testing, attached, originallyOn, measuring, deferredRestore;
static unsigned phase;
static double began, lastImage;
static Counts startCounts, totals[3];
#ifdef GP_MOCK
static double mockTime;
static bool simulateNoImage;
static double now(void){return mockTime;}
#else
static double now(void) { return NSProcessInfo.processInfo.systemUptime; }
#endif
static Counts counts(void) {
    video_t *v=obs_get_video();
    return (Counts){obs_get_total_frames(),obs_get_lagged_frames(),v?video_output_get_skipped_frames(v):0};
}
static void detach(void) {
    [displayLink invalidate]; displayLink=nil;
    if(attached){
        obs_remove_raw_video_callback(ingest,&slot);
        attached=false;
        LOG("Miniatura %s: %llu quadros recebidos, %llu atualizações da imagem em %.2f s",
            mode_name(current),slot.received,drawn,now()-previewStart);
    }
    [panel orderOut:nil]; view.image=nil;
}
static void finish(NSString *why) {
    if(!active) return;
    [timer invalidate]; timer=nil;
    detach();
    if (originallyOn && !obs_frontend_preview_enabled()) {
        if (!obs_frontend_preview_program_mode_active()) obs_frontend_set_preview_enabled(true);
        else deferredRestore=true;
    }
    if(testing && why) {
        report=[@"Comparação interrompida. " stringByAppendingString:why];
        pendingReport=true;
    }
    if(why) LOG("%s",why.UTF8String);
    testing=active=false;
    current=Native;
}
#ifdef GP_MOCK
static void showPanel(uint32_t w,uint32_t h){(void)w;(void)h;}
static void drawLatest(void){if(!simulateNoImage)lastImage=now();}
#else
// Draw only fresh frames on display refresh. Keep the video callback off the UI thread.
static void drawLatest(void);
@interface GPThumbnailView : NSImageView
- (void)refreshPreview:(CADisplayLink *)sender;
@end
@implementation GPThumbnailView
- (void)refreshPreview:(CADisplayLink *)sender {
    if(sender==displayLink && attached && current==Smooth) drawLatest();
}
@end
static void showPanel(uint32_t w,uint32_t h) {
    if(!panel) {
        panel=[[NSPanel alloc] initWithContentRect:NSMakeRect(0,0,400,225)
        styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskResizable|NSWindowStyleMaskUtilityWindow
        backing:NSBackingStoreBuffered defer:NO];
        panel.title=@"Gryphon  ·  Prévia leve";
        panel.releasedWhenClosed=NO;
        panel.floatingPanel=YES; panel.hidesOnDeactivate=YES;
        panel.backgroundColor=NSColor.blackColor;
        view=[[GPThumbnailView alloc] initWithFrame:panel.contentView.bounds];
        view.imageScaling=NSImageScaleProportionallyUpOrDown;
        view.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;
        panel.contentView=view;
        [panel center];
    }
    double s=400.0/fmax(w,h);
    [panel setContentSize:NSMakeSize(w*s,h*s)];
    panel.contentAspectRatio=NSMakeSize(w,h);
    panel.title=choice==Smooth ? @"Gryphon  ·  Prévia fluida (30 FPS)" : @"Gryphon  ·  Prévia leve (10 FPS)";
    [panel orderFront:nil];
    if(choice==Smooth) {
        displayLink=[view displayLinkWithTarget:view selector:@selector(refreshPreview:)];
        [displayLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    }
}
// Called only on the main thread. AppKit never reads libobs frame storage.
static void drawLatest(void) {
    NSData *pixels=nil;
    pthread_mutex_lock(&slot.lock);
    uint32_t w=slot.width,h=slot.height;
    if(slot.fresh){ pixels=[NSData dataWithBytes:slot.bytes length:w*h*4]; slot.fresh=false; }
    pthread_mutex_unlock(&slot.lock);
    if(!pixels) return;
    CGDataProviderRef provider=CGDataProviderCreateWithCFData((__bridge CFDataRef)pixels);
    CGColorSpaceRef space=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGImageRef image=CGImageCreate(w,h,8,32,w*4,space,kCGBitmapByteOrder32Little|kCGImageAlphaNoneSkipFirst,
                                 provider,NULL,false,kCGRenderingIntentDefault);
    CGDataProviderRelease(provider); CGColorSpaceRelease(space);
    if(image) {
        view.image=[[NSImage alloc] initWithCGImage:image size:NSMakeSize(w,h)];
        CGImageRelease(image); lastImage=now(); drawn++;
    }
}
#endif
static bool apply(enum GPMode m) {
    if (current!=m) detach();
    if((m==Light || m==Smooth) && !attached) {
        video_t *v=obs_get_video();
        struct video_scale_info dst={0};
        uint32_t divisor=plan(v?video_output_get_info(v):NULL,&dst,m);
        if (!divisor) { finish(@"Formato fora do teste SDR. Prévia restaurada."); return false; }
        resetSlot(&slot,dst);
        showPanel(dst.width,dst.height);
        drawn=0; previewStart=lastImage=now();
        obs_add_raw_video_callback2(&dst,divisor,ingest,&slot);
        attached=true;
        LOG("Miniatura %ux%u, divisor %u",dst.width,dst.height,divisor);
    }
    if (obs_frontend_preview_enabled()!=(m==Native)) obs_frontend_set_preview_enabled(m==Native);
    current=m;
    measuring=false; began=now();
    LOG("Modo %s",mode_name(current));
    return true;
}
static void tick(void) {
    if(!active) return;
    if(!obs_frontend_recording_active() || obs_frontend_streaming_active() ||
       obs_frontend_recording_paused() || obs_frontend_preview_program_mode_active()) {
        finish(@"Mudança no estado do OBS."); return;
    }
    if(obs_frontend_preview_enabled()!=(current==Native)) {
        originallyOn=false; finish(@"Controle manual da prévia."); return;
    }
    if(attached) {
        // A hidden view may stop receiving display refresh callbacks. Check the
        // input while hidden without drawing into an invisible panel.
        if(!displayLink) drawLatest();
        else if(!panel.visible || !(panel.occlusionState & NSWindowOcclusionStateVisible)) {
            pthread_mutex_lock(&slot.lock);
            bool fresh=slot.fresh;
            slot.fresh=false;
            pthread_mutex_unlock(&slot.lock);
            if(fresh) lastImage=now();
        }
        if(now()-lastImage>2.5) {finish(@"Miniatura sem quadros. Volta à prévia do OBS.");return;}
    }
    if(!testing) return;
    double elapsed=now()-began;
    if(!measuring && elapsed>=2) {startCounts=counts();measuring=true;return;}
    if(elapsed<10) return;
    Counts end=counts();
    if(elapsed>11 || !accumulate(&totals[current],startCounts,end)) {
        finish(@"Contadores reiniciados ou medição interrompida.");return;
    }
    LOG("Bloco %u %s: render=%u/%u, fila=%u",phase+1,mode_name(current),
        end.lag-startCounts.lag,end.total-startCounts.total,end.skipped-startCounts.skipped);
    if(++phase<6){apply(sequence[phase]);return;}
    NSMutableString *out=[NSMutableString stringWithString:@"Atraso de renderização e quadros pulados na fila de vídeo\n"];
    for(int m=0;m<3;m++) {
        Counts c=totals[m];
        [out appendFormat:@"\n%@ — %.2f%% (%u/%u) · fila %u",[NSString stringWithUTF8String:mode_name(m)],100.0*c.lag/c.total,c.lag,c.total,c.skipped];
    }
    report=[out copy]; pendingReport=true; LOG("%s",report.UTF8String);
    finish(nil);
}
static void start(void) {
    if(active || choice==Native || exiting || !obs_frontend_recording_active() ||
       obs_frontend_recording_paused() || obs_frontend_streaming_active() ||
       obs_frontend_preview_program_mode_active() || !obs_frontend_preview_enabled()) return;
    active=true;originallyOn=true;testing=choice==Compare;phase=0;
    if(testing) {choice=Native;report=nil;pendingReport=false;memset(totals,0,sizeof totals);}
    if(!apply(testing?sequence[0]:choice))return;
    timer=[NSTimer timerWithTimeInterval:0.10 repeats:YES block:^(NSTimer *unused){(void)unused; tick();}];
    [NSRunLoop.mainRunLoop addTimer:timer forMode:NSRunLoopCommonModes];
}
static void menu(void *unused) {
    (void)unused;
    if(exiting || !NSThread.isMainThread)return;
    if(active){finish(@"Interrompido pelo menu.");choice=Native;return;}
    NSAlert *a=[NSAlert new];
    a.messageText=@"Gryphon Preview  ·  OBS 33";
    a.informativeText=[NSString stringWithFormat:
      @"Modo nesta sessão: %@. Use com a prévia ligada e o Modo Estúdio desligado.\n\n"
      @"A miniatura aparece ao gravar e se oculta ao sair do OBS. Escolha até 30 FPS para acompanhar movimento ou até 10 FPS para poupar recursos. "
      @"Evite capturar o monitor inteiro. O comparativo testa a prévia do OBS, a de 10 FPS e o modo sem prévia. "
      @"A gravação continua até você pará-la. Para cancelar um modo ativo, abra este menu de novo.\n\n%@",
      [NSString stringWithUTF8String:mode_name(choice)],report?:@"Depois de parar a gravação, veja o resultado na janela do plugin ou neste menu."];
    for(NSString *title in @[@"Fechar",@"Prévia fluida (30 FPS)",@"Prévia leve (10 FPS)",@"Sem prévia",@"Comparar 60 s",@"Padrão do OBS"])
        [a addButtonWithTitle:title];
    NSInteger item=[a runModal]-NSAlertFirstButtonReturn;
    if(item<1 || item>5 || exiting)return;
    choice=((enum GPMode[]){Native,Smooth,Light,Off,Compare,Native})[item];
    LOG("Selecionado: %s",mode_name(choice));
    start();
}
static void event(int ev,void *unused) {
    (void)unused;
    if(!NSThread.isMainThread) {LOG("Evento fora da interface ignorado: %d",ev);return;}
    if(ev==GP_EXIT || ev==GP_SHUTDOWN){exiting=true; finish(@"Encerramento.");return;}
    if(exiting)return;
    if(ev==GP_REC_START) {
        [resultsWindow orderOut:nil];
        pendingReport=false;
        start();
    }
    if(ev==GP_REC_STOPPING || ev==GP_REC_STOP || ev==GP_LIVE_START || ev==GP_STUDIO ||
       ev==GP_CLEANUP || ev==GP_PAUSE || ev==GP_PROFILE || ev==GP_COLLECTION || (testing && ev==GP_SCENE))
        finish(@"Parada ou alteração da sessão.");
    if(ev==GP_REC_STOP) presentReport();
    if(ev==GP_STUDIO_OFF && deferredRestore){deferredRestore=false;obs_frontend_set_preview_enabled(true);}
}
void obs_module_set_pointer(void *p) {(void)p;}
uint32_t obs_module_ver(void){return 0x21000003u;}
const char *obs_module_name(void){return "Gryphon Preview";}
const char *obs_module_description(void){return "Prévia opcional de baixa frequência e comparação de renderização para gravações SDR.";}
const char *obs_module_author(void){return "Gryphon Studio";}
bool obs_module_load(void) {
    if((obs_get_version()>>24)!=33)return false;
    obs_frontend_add_tools_menu_item("Gryphon Preview…",menu,NULL);
    obs_frontend_add_event_callback(event,NULL);
    LOG("0.1.2 carregado. Inativo até seleção em Ferramentas.");
    return true;
}
void obs_module_unload(void) {
    obs_frontend_remove_event_callback(event,NULL);
    if(NSThread.isMainThread){finish(nil);[resultsWindow close];resultsWindow=nil;[panel close];panel=nil;view=nil;report=nil;}
}
