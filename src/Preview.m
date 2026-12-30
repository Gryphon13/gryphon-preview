// SPDX-License-Identifier: GPL-2.0-or-later
#import <AppKit/AppKit.h>
#import <QuartzCore/QuartzCore.h>
#include "frames.h"
#ifndef GP_MOCK
#import <AVFoundation/AVFoundation.h>
#include "delivery.h"
static GPDelivery delivery;
static uint64_t hiddenSeen, recHidden, recMerged;
static NVMailbox mailbox={.lock=PTHREAD_MUTEX_INITIALIZER};
static AVSampleBufferDisplayLayer *videoLayer;
static bool direct;
#endif
#define LOG(...) blog(GP_LOG_INFO, "[GryphonPreview] " __VA_ARGS__)
#include "layout.h"
static bool docked, continuous;
#ifndef GP_MOCK
static double nextLayout;
static CALayer *surface;
#endif
static NSTimer *openTimer;
#ifdef GP_MOCK
static int autoMock;
static int wantsAuto(void) {return autoMock;}
#else
static NSString *preferenceKey(void) {
    char *name=obs_frontend_get_current_profile();
    if(!name)return nil;
    NSString *profile=[NSString stringWithUTF8String:name];
    bfree(name);
    return profile.length?[@"br.com.gryphonstudio.SmoothOnOpen." stringByAppendingString:profile]:nil;
}
static int wantsAuto(void) {
    NSString *key=preferenceKey();
    return key ? (int)[NSUserDefaults.standardUserDefaults integerForKey:key] : 0;
}
#endif
// Persist explicit IDs, independent of the menu order and GPMode enum.
// Values 1 and 2 belong to the original 30 FPS presets.
static enum GPMode savedMode(int value) {
    switch (value) {
        case 1: return Smooth;
        case 2: return HD;
        case 3: return HD60;
        default: return Native;
    }
}
static int presetForChoice(enum GPMode mode, bool remember, int previous) {
    if (!remember) return 0;
    switch (mode) {
        case Smooth: return 1;
        case HD: return 2;
        case HD60: return 3;
        case FullRate: return savedMode(previous)==Native ? 0 : previous;
        default: return 0;
    }
}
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
static double recTime,liveTime;
static bool liveMeasured;
static Counts liveStart;
static uint64_t liveDrawn;
static bool livePreview(void) {
    // Only an attached HD60 preview can survive the transition to a live output.
    return active && continuous && attached && current==HD60 && !testing;
}
static uint64_t delivered(void) {
#ifndef GP_MOCK
    if(delivery.queue)return delivery.sent;
#endif
    return drawn;
}
static void endLiveMeasurement(bool interrupted) {
    if(!liveMeasured)return;
    liveMeasured=false;
    Counts delta={0};
    uint64_t end=delivered();
    if(end>=liveDrawn && accumulate(&delta,liveStart,counts()))
        LOG("Transmissão HD 60%s: %llu entregas em %.2f s, render=%u/%u, fila=%u",
            interrupted?" (parcial)":"",end-liveDrawn,now()-liveTime,delta.lag,delta.total,delta.skipped);
}
static void detach(void) {
    endLiveMeasurement(true);
    recTime=0;
    [displayLink invalidate]; displayLink=nil;
    if(attached){
#ifndef GP_MOCK
        if(direct){
            if(delivery.queue){
                obs_remove_raw_video_callback(gpReceive,&delivery);
                gpEnd(&delivery);
                drawn=delivery.sent;
            }else obs_remove_raw_video_callback(ingestNV,&mailbox);
            slot.received=mailbox.received;
            LOG("NV12: %llu substituições de prévia antes de exibir.",mailbox.overwritten);
            [videoLayer removeFromSuperlayer];videoLayer=nil;
            closeMailbox(&mailbox);direct=false;
        }else
#endif
        { obs_remove_raw_video_callback(ingest,&slot); }
        attached=false;
        LOG("Miniatura %s: %llu quadros recebidos, %llu atualizações da imagem em %.2f s",
            mode_name(current),slot.received,drawn,now()-previewStart);
    }
    [panel orderOut:nil]; view.image=nil;
    #ifndef GP_MOCK
    if(docked){[surface removeFromSuperlayer];surface=nil;docked=false;}
#endif
    view=nil;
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
    continuous=false;testing=active=false;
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
    if(sender==displayLink && attached && fluid(current)) drawLatest();
}
@end
static bool dockView(bool verbose) {
    NSView *root=mainContent();
    NSRect rect=canvasRect(root,verbose);
    CALayer *host=root.layer;
    if(NSIsEmptyRect(rect) || !host)return false;
    // The Qt content view owns the backing store. Do not insert a native
    // subview or paint into it. The preview has its own clipped layer.
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if(!surface){
        surface=direct?videoLayer:[CALayer layer];
        surface.backgroundColor=NSColor.blackColor.CGColor;
        surface.masksToBounds=YES;
        surface.contentsGravity=kCAGravityResizeAspect;
        surface.zPosition=1;
    }
    if(!NSEqualRects(surface.frame,rect))surface.frame=rect;
    if(surface.superlayer!=host)[host addSublayer:surface];
    [CATransaction commit];
    return true;
}
static void showPanel(uint32_t w,uint32_t h) {
    view=[[GPThumbnailView alloc] initWithFrame:NSMakeRect(0,0,400,225)];
    view.imageScaling=NSImageScaleProportionallyUpOrDown;
    view.wantsLayer=YES;
    view.layer.backgroundColor=NSColor.blackColor.CGColor;
    if(direct){
        videoLayer=[AVSampleBufferDisplayLayer layer];
        videoLayer.videoGravity=AVLayerVideoGravityResizeAspect;
    }
    docked=fluid(choice) && dockView(true);
    nextLayout=now()+0.4;
    if(!docked) {
    if(!panel) {
        panel=[[NSPanel alloc] initWithContentRect:NSMakeRect(0,0,400,225)
        styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskResizable|NSWindowStyleMaskUtilityWindow
        backing:NSBackingStoreBuffered defer:NO];
        panel.title=@"Gryphon  ·  Prévia leve";
        panel.releasedWhenClosed=NO;
        panel.floatingPanel=YES; panel.hidesOnDeactivate=YES;
        panel.backgroundColor=NSColor.blackColor;

        [panel center];
    }
    view.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;
    panel.contentView=view;
    double s=(fluid(choice)?800.0:400.0)/fmax(w,h);
    [panel setContentSize:NSMakeSize(w*s,h*s)];
    panel.contentAspectRatio=NSMakeSize(w,h);
    panel.title=choice==HD60 ? @"Gryphon  ·  Full HD (60 FPS)" : choice==HD ? @"Gryphon  ·  HD (30 FPS)" : choice==FullRate ? @"Gryphon  ·  Teste (60 FPS)" : choice==Smooth ? @"Gryphon  ·  Prévia fluida (30 FPS)" : @"Gryphon  ·  Prévia leve (10 FPS)";
    if(direct){
        videoLayer.frame=view.bounds;
        videoLayer.autoresizingMask=kCALayerWidthSizable|kCALayerHeightSizable;
        [view.layer addSublayer:videoLayer];
    }
    [panel orderFront:nil];
    }else LOG("Prévia integrada à área central.");
    if(fluid(choice) && choice!=HD60) {
        NSView *driver=docked?mainContent():view;
        displayLink=[driver displayLinkWithTarget:view selector:@selector(refreshPreview:)];
        [displayLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    }
}
// Called only on the main thread. AppKit never reads libobs frame storage.
static void drawLatest(void) {
    if(direct){
        AVSampleBufferVideoRenderer *renderer=videoLayer.sampleBufferRenderer;
        if(!renderer.readyForMoreMediaData)return;
        CVPixelBufferRef image=takeNV(&mailbox);
        if(!image)return;
        if(gpEnqueue(renderer,&mailbox,image)){lastImage=now();drawn++;}
        CVPixelBufferRelease(image);
        return;
    }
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
        if(docked){
            [CATransaction begin];[CATransaction setDisableActions:YES];
            surface.contents=(__bridge id)image;
            [CATransaction commit];
        }else view.image=[[NSImage alloc] initWithCGImage:image size:NSMakeSize(w,h)];
        CGImageRelease(image); lastImage=now(); drawn++;
    }
}
#endif
static bool apply(enum GPMode m) {
    if (current!=m) detach();
    struct video_scale_info dst={0};
    uint32_t divisor=0;
    if((m==Light || fluid(m)) && !attached) {
        video_t *v=obs_get_video();
        divisor=plan(v?video_output_get_info(v):NULL,&dst,m);
        if (!divisor) { finish(@"Formato fora do teste SDR. Prévia restaurada."); return false; }
#ifndef GP_MOCK
        // Match the output exactly so libobs never invokes its BGRA scaler.
        const struct video_output_info *info=video_output_get_info(v);
        direct=(m==HD || m==HD60) && openMailbox(&mailbox,info);
        if(direct)dst=(struct video_scale_info){info->format,info->width,info->height,info->range,info->colorspace};
        else if(m==HD60){finish(@"HD 60 requer NV12 SDR Rec.709 até 1080p.");return false;}
#endif
        resetSlot(&slot,dst);

        drawn=0; previewStart=lastImage=now();
#ifndef GP_MOCK
        if(direct){
            // For HD60 wait for showPanel to construct the renderer first.
            if(m!=HD60)obs_add_raw_video_callback2(&dst,divisor,ingestNV,&mailbox);
            LOG("NV12 direto %ux%u, faixa %d",dst.width,dst.height,dst.range);
        }else
#endif
        { obs_add_raw_video_callback2(&dst,divisor,ingest,&slot); }
        attached=true;
        LOG("Miniatura %ux%u, divisor %u",dst.width,dst.height,divisor);
    }
#ifndef GP_MOCK
    if(fluid(m))rememberToolbar();
#endif
    if (obs_frontend_preview_enabled()!=(m==Native)) obs_frontend_set_preview_enabled(m==Native);
    current=m;
    if(attached && !view){
        showPanel(slot.width,slot.height);
#ifndef GP_MOCK
        if(m==HD60){
            hiddenSeen=0;
            gpBegin(&delivery,&mailbox,videoLayer.sampleBufferRenderer);
            obs_add_raw_video_callback2(&dst,divisor,gpReceive,&delivery);
            LOG("HD 60: entrega NV12 em fila serial, sem temporizador da interface.");
        }
#endif
    }
    measuring=false; began=now();
    LOG("Modo %s",mode_name(current));
    return true;
}
static void tick(void) {
    if(!active) return;
    if((!continuous && !obs_frontend_recording_active()) || (obs_frontend_streaming_active() && !livePreview()) ||
       obs_frontend_recording_paused() || obs_frontend_preview_program_mode_active()) {
        finish(@"Mudança no estado do OBS."); return;
    }
    if(obs_frontend_preview_enabled()!=(current==Native)) {
        originallyOn=false; finish(@"Controle manual da prévia."); return;
    }
    if(attached) {
#ifndef GP_MOCK
        if(docked && now()>=nextLayout){
            nextLayout=now()+0.5;
            if(!dockView(false)){finish(@"Área central indisponível.");return;}
        }
#endif
        // A hidden view may stop receiving display refresh callbacks. Check the
        // input while hidden without drawing into an invisible panel.
        NSWindow *window=view.window;
#ifndef GP_MOCK
        if(docked)window=mainContent().window;
#endif
#ifndef GP_MOCK
        if(delivery.queue) {
            bool hidden=!window.visible || !(window.occlusionState & NSWindowOcclusionStateVisible);
            gpVisibility(&delivery,hidden);
            uint64_t sent=delivery.sent, skipped=delivery.hiddenInputs;
            if(sent!=drawn || skipped!=hiddenSeen)lastImage=now();
            drawn=sent;hiddenSeen=skipped;
        }else
#endif
        if(!displayLink) drawLatest();
        else if(!window.visible || !(window.occlusionState & NSWindowOcclusionStateVisible)) {
#ifndef GP_MOCK
            if(direct){
                pthread_mutex_lock(&mailbox.lock);
                if(mailbox.fresh)lastImage=now();
                mailbox.fresh=false;
                pthread_mutex_unlock(&mailbox.lock);
            }else
#endif
            {
            pthread_mutex_lock(&slot.lock);
            bool fresh=slot.fresh;
            slot.fresh=false;
            pthread_mutex_unlock(&slot.lock);
            if(fresh) lastImage=now();
            }
        }
        if(now()-lastImage>2.5) {
#ifndef GP_MOCK
            if(delivery.queue){
                GPStats stalled=gpSnapshot(&delivery,false);
                LOG("HD 60 sem avanço: ocupado=%llu sem buffer novo=%llu erro=%llu",
                    stalled.busy,stalled.unavailable,stalled.failed);
            }
#endif
            finish(@"Miniatura sem quadros. Volta à prévia do OBS.");return;
        }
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
static void startWithPreview(bool beforeRecording) {
    if(active || choice==Native || exiting || (!beforeRecording && !obs_frontend_recording_active()) ||
       obs_frontend_recording_paused() || obs_frontend_streaming_active() ||
       obs_frontend_preview_program_mode_active() || (!beforeRecording && !obs_frontend_preview_enabled())) return;
    if(beforeRecording && !obs_frontend_preview_enabled())obs_frontend_set_preview_enabled(true);
    continuous=beforeRecording;active=true;originallyOn=true;testing=choice==Compare;phase=0;
    if(testing) {choice=Native;report=nil;pendingReport=false;memset(totals,0,sizeof totals);}
    if(!apply(testing?sequence[0]:choice))return;
    timer=[NSTimer timerWithTimeInterval:0.10 repeats:YES block:^(NSTimer *unused){(void)unused; tick();}];
    [NSRunLoop.mainRunLoop addTimer:timer forMode:NSRunLoopCommonModes];
}
static void start(void){startWithPreview(false);}
static void cancelOpen(void) {
    [openTimer invalidate];openTimer=nil;
}
static void scheduleOpen(void);
static bool waitedForCanvas;
static void autoOpen(void){
    cancelOpen();
    if(exiting || active || obs_frontend_streaming_active() ||
       obs_frontend_preview_program_mode_active())return;
    enum GPMode requested=savedMode(wantsAuto());
    if(requested==Native)return;
    // When the last session ended with the native preview hidden, Qt needs
    // an event-loop pass to lay out its toolbar before we measure the canvas.
    if(!obs_frontend_preview_enabled() && !waitedForCanvas){
        waitedForCanvas=true;
        obs_frontend_set_preview_enabled(true);
        scheduleOpen();
        return;
    }
    waitedForCanvas=false;
    choice=requested;
    startWithPreview(true);
    if(active)LOG("Prévia automática ativada para o perfil atual: %s.",mode_name(current));
}
static void scheduleOpen(void) {
    cancelOpen();
    openTimer=[NSTimer scheduledTimerWithTimeInterval:0.7 repeats:NO block:^(NSTimer *unused){(void)unused;autoOpen();}];
}
static void menu(void *unused) {
    (void)unused;
    if(exiting || !NSThread.isMainThread)return;
    cancelOpen();
    if(active && !continuous){finish(@"Interrompido pelo menu.");choice=Native;return;}
    bool wasAuto=continuous;
    if(wasAuto) finish(@"Ajustando a prévia.");
    NSButton *autoButton=[NSButton checkboxWithTitle:@"Abrir com este perfil" target:nil action:NULL];
    autoButton.state=savedMode(wantsAuto())!=Native?NSControlStateValueOn:NSControlStateValueOff;
    NSAlert *a=[NSAlert new];
    a.accessoryView=autoButton;
    a.messageText=@"Gryphon Preview  ·  OBS 33";
    a.informativeText=[NSString stringWithFormat:
      @"Modo atual: %@. A gravação mantém a taxa do OBS.\n\n"
      @"Marque a caixa para lembrar a prévia de 30 FPS ou Full HD 60 neste perfil. Apenas Full HD 60 continua durante uma live. O teste 360p60 é temporário. Padrão do OBS desativa a abertura automática.\n\n%@",
      [NSString stringWithUTF8String:mode_name(choice)],report?:@"As opções de 10 FPS, sem prévia e comparação atuam durante a gravação."];
    for(NSString *title in @[@"Fechar",@"Prévia fluida (30 FPS)",@"Prévia leve (10 FPS)",@"Sem prévia",@"Comparar 60 s",@"Padrão do OBS",@"Testar 360p (60 FPS)",@"HD (30 FPS)",@"Full HD (60 FPS)"])
        [a addButtonWithTitle:title];
    NSInteger item=[a runModal]-NSAlertFirstButtonReturn;
    if(exiting)return;
    if(item<1 || item>8){if(wasAuto)startWithPreview(true);return;}
    choice=((enum GPMode[]){Native,Smooth,Light,Off,Compare,Native,FullRate,HD,HD60})[item];
    LOG("Selecionado: %s",mode_name(choice));
    int preset=presetForChoice(choice,autoButton.state==NSControlStateValueOn,wantsAuto());
#ifdef GP_MOCK
    autoMock=preset;
#else
    NSString *key=preferenceKey();
    if(key) [NSUserDefaults.standardUserDefaults setInteger:preset forKey:key];
#endif
    if(fluid(choice))startWithPreview(true);else start();
}
static Counts recStart;
static uint64_t recDrawn;
static void event(int ev,void *unused) {
    (void)unused;
    if(!NSThread.isMainThread) {LOG("Evento fora da interface ignorado: %d",ev);return;}
    if(ev==GP_EXIT || ev==GP_SHUTDOWN){exiting=true;cancelOpen(); finish(@"Encerramento.");return;}
    if(exiting)return;
    if(ev==GP_LOADED){waitedForCanvas=false;scheduleOpen();return;}
    if(ev==GP_PROFILE_CHANGING || ev==GP_COLLECTION_CHANGING || ev==GP_CLEANUP ||
       ev==GP_PROFILE || ev==GP_COLLECTION){
        waitedForCanvas=false;cancelOpen();finish(@"Troca de perfil ou coleção.");choice=Native;
        if(ev==GP_PROFILE || ev==GP_COLLECTION)scheduleOpen();
        return;
    }
    if(ev==GP_LIVE_STARTED && livePreview() && !liveMeasured){
        liveStart=counts();liveDrawn=delivered();liveTime=now();liveMeasured=true;
        LOG("Transmissão iniciada com HD 60 já ativo.");
    }
    if(ev==GP_LIVE_STOPPED)endLiveMeasurement(false);
    if(ev==GP_REC_START) {
        [resultsWindow orderOut:nil];
        pendingReport=false;
        start();
        if(continuous){
#ifndef GP_MOCK
            if(delivery.queue){
                gpSnapshot(&delivery,true);
                recHidden=delivery.hiddenInputs;recMerged=delivery.merged;
                drawn=delivery.sent;
            }
#endif
            recTime=now();recDrawn=drawn;recStart=counts();
        }
    }
    if(ev==GP_REC_STOP && continuous && recTime>0 && drawn>=recDrawn) {
        uint64_t submissions=drawn-recDrawn;
#ifndef GP_MOCK
        if(delivery.queue){
            GPStats s=gpSnapshot(&delivery,false);
            submissions=s.pace.sent;
            LOG("HD 60 intervalos em ms: p95=%u p99=%u max=%.2f acima de 33,33 ms=%llu",
                gpPercentile(&s.pace,95),gpPercentile(&s.pace,99),s.pace.longest/1e6,s.pace.gaps);
            uint64_t hidden=delivery.hiddenInputs-recHidden, merged=delivery.merged-recMerged;
            LOG("HD 60: ocupado=%llu sem buffer novo=%llu erro=%llu ocultos=%llu avisos agrupados=%llu",
                s.busy,s.unavailable,s.failed,hidden,merged);
            LOG("HD 60: tentativas de recuperar renderizador=%llu",s.flushes);
        }
#endif
        LOG("Durante gravação %s: %llu atualizações em %.2f s",mode_name(current),submissions,now()-recTime);
        Counts delta={0};
        if(accumulate(&delta,recStart,counts()))
            LOG("Janela de gravação: render=%u/%u, fila=%u",delta.lag,delta.total,delta.skipped);
        recTime=0;
    }
    if((!continuous && (ev==GP_REC_STOPPING || ev==GP_REC_STOP)) || (ev==GP_LIVE_START && !livePreview()) || ev==GP_STUDIO ||
       ev==GP_PAUSE || (testing && ev==GP_SCENE))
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
    LOG("0.1.9 carregado. Abertura por perfil.");
    return true;
}
void obs_module_unload(void) {
    obs_frontend_remove_event_callback(event,NULL);
    if(NSThread.isMainThread){cancelOpen();finish(nil);[resultsWindow close];resultsWindow=nil;[panel close];panel=nil;view=nil;report=nil;}
}
