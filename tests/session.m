// SPDX-License-Identifier: GPL-2.0-or-later
// Mock only the host/clock and the GUI display surface. Run the actual state machine.
#define GP_MOCK
#include "../src/Preview.m"
#include <assert.h>
#include <stdarg.h>
static bool rec,stream,paused,studio,enabled=true;
static int hookCount;
static void (*callback)(int,void *);
static void (*tool)(void *);
static Counts metrics;
uint32_t obs_get_version(void){return 0x21000003;}
video_t *obs_get_video(void){return (video_t *)&metrics;}
const struct video_output_info *video_output_get_info(const video_t *v){
    static struct video_output_info i={"test",GP_NV12,60,1,1920,1080,8,GP_709,1};
    assert(v); return &i;
}
uint32_t obs_get_total_frames(void){return metrics.total;}
uint32_t obs_get_lagged_frames(void){return metrics.lag;}
uint32_t video_output_get_skipped_frames(const video_t *v){assert(v);return metrics.skipped;}
void obs_add_raw_video_callback2(const struct video_scale_info *s,uint32_t d,video_cb cb,void *p){
    assert(!hookCount && d==((choice==FullRate || choice==HD60) ? 1u : fluid(choice) ? 2u : 6u) && s->width==(choice==HD?1280u:640u) && s->height==(choice==HD?720u:360u) && cb==ingest && p==&slot);hookCount++;
}
void obs_remove_raw_video_callback(video_cb cb,void *p){assert(hookCount==1 && cb==ingest && p==&slot);hookCount--;}
void blog(int l,const char *format,...){(void)l;(void)format;}
bool obs_frontend_preview_program_mode_active(void){return studio;}
bool obs_frontend_preview_enabled(void){return enabled;}
void obs_frontend_set_preview_enabled(bool on){assert(!studio);enabled=on;}
bool obs_frontend_recording_active(void){return rec;}
bool obs_frontend_streaming_active(void){return stream;}
bool obs_frontend_recording_paused(void){return paused;}
void obs_frontend_add_tools_menu_item(const char *name,void(*cb)(void*),void *p){assert(name && !p);tool=cb;}
void obs_frontend_add_event_callback(void(*cb)(int,void *),void *p){assert(!p);callback=cb;}
void obs_frontend_remove_event_callback(void(*cb)(int,void *),void *p){assert(callback==cb && !p);callback=NULL;}
static void sendEvent(int eventID){callback(eventID,NULL);}
int main(void){@autoreleasepool {
    assert(obs_module_load() && callback && tool);
    NSRect zoom=NSMakeRect(150,608,21,16), center=NSMakeRect(600,320,150,32);
    assert(NSEqualRects(canvasForToolbar(NSMakeSize(1600,920),zoom,center),NSMakeRect(150,0,1050,608)));
    assert(NSIsEmptyRect(canvasForToolbar(NSMakeSize(900,800),zoom,center)));
    assert(NSIsEmptyRect(canvasForToolbar(NSMakeSize(1600,920),NSZeroRect,center)));
    sendEvent(GP_LOADED);assert(openTimer);autoOpen();assert(!active && !openTimer);
    autoMock=true;enabled=false;sendEvent(GP_LOADED);autoOpen();assert(enabled && openTimer && !active);autoOpen();assert(active && continuous && !enabled && attached && !rec);
    tick();assert(active);rec=true;sendEvent(5);assert(active && hookCount==1);
    sendEvent(6);rec=false;sendEvent(7);assert(active && attached && continuous);
    sendEvent(GP_PROFILE_CHANGING);assert(!active && enabled && hookCount==0);
    autoMock=2;sendEvent(GP_PROFILE);autoOpen();assert(active && current==HD && continuous);sendEvent(GP_PROFILE_CHANGING);
    assert(presetForChoice(Smooth,true,3)==1 && presetForChoice(HD,true,3)==2);
    assert(presetForChoice(HD60,false,3)==0 && presetForChoice(Native,true,3)==0);
    assert(presetForChoice(FullRate,true,3)==3 && presetForChoice(FullRate,true,0)==0);
    autoMock=99;enabled=false;sendEvent(GP_PROFILE);autoOpen();
    assert(!active && !enabled && !openTimer && choice==Native);
    autoMock=presetForChoice(HD60,true,2);assert(autoMock==3);
    sendEvent(GP_LOADED);autoOpen();assert(openTimer && enabled && !active);
    autoOpen();assert(active && !enabled && livePreview() && current==HD60 && hookCount==1);
    sendEvent(GP_LIVE_START);stream=true;sendEvent(GP_LIVE_STARTED);
    mockTime+=1;rec=true;sendEvent(GP_REC_START);tick();assert(liveMeasured && recTime>0 && hookCount==1);
    mockTime+=2;metrics.total+=120;
    rec=false;sendEvent(GP_REC_STOP);stream=false;sendEvent(GP_LIVE_STOPPED);
    assert(!liveMeasured && livePreview() && hookCount==1);
    sendEvent(GP_PROFILE_CHANGING);assert(!active && enabled && hookCount==0);
    sendEvent(GP_PROFILE);autoOpen();assert(livePreview());sendEvent(GP_PROFILE_CHANGING);
    puts("PASS: saved HD60 startup, hidden canvas, concurrent outputs, profile reload and legacy modes");
    autoMock=false;sendEvent(GP_PROFILE);autoOpen();assert(!active && choice==Native);
    autoMock=true;studio=true;autoOpen();assert(!active && enabled);
    studio=false;stream=true;autoOpen();assert(!active && enabled);
    autoMock=false;stream=false;
    choice=HD60;startWithPreview(true);tick();assert(active && continuous && !enabled && attached);
    sendEvent(GP_PROFILE_CHANGING);assert(!active && enabled && !hookCount && choice==Native);
    choice=HD60;startWithPreview(true);
    sendEvent(GP_LIVE_START);stream=true;sendEvent(GP_LIVE_STARTED);tick();
    assert(liveMeasured && livePreview() && hookCount==1 && !enabled);
    rec=true;sendEvent(GP_REC_START);metrics.total+=120;mockTime+=2;
    rec=false;sendEvent(GP_REC_STOP);tick();assert(liveMeasured && active && !enabled);
    stream=false;sendEvent(GP_LIVE_STOPPED);assert(!liveMeasured && livePreview());
    rec=true;sendEvent(GP_REC_START);sendEvent(GP_LIVE_START);stream=true;sendEvent(GP_LIVE_STARTED);
    mockTime+=1;metrics.total+=60;stream=false;sendEvent(GP_LIVE_STOPPED);
    assert(!liveMeasured && recTime>0 && livePreview());rec=false;sendEvent(GP_REC_STOP);
    sendEvent(GP_LIVE_START);stream=true;sendEvent(GP_LIVE_STARTED);
    sendEvent(GP_PROFILE_CHANGING);assert(!active && !liveMeasured && !hookCount && enabled);
    choice=HD60;startWithPreview(true);assert(!active);stream=false;
    choice=HD;startWithPreview(true);sendEvent(GP_LIVE_START);assert(!active && enabled);
    puts("PASS: HD60 live opt-in, concurrent recording, stop order and profile cleanup");
    choice=FullRate;startWithPreview(true);tick();assert(active && continuous && !enabled && attached);
    rec=true;sendEvent(5);sendEvent(6);rec=false;sendEvent(7);assert(active && !enabled);
    sendEvent(GP_PROFILE_CHANGING);assert(!active && enabled && !hookCount && choice==Native);
    rec=true;sendEvent(5);assert(!active && enabled);
    choice=Smooth;sendEvent(5);assert(active && attached && current==Smooth && !enabled);
    sendEvent(6);assert(!active && !attached && !hookCount && enabled);
    sendEvent(5);assert(active && hookCount==1 && current==Smooth);
    simulateNoImage=true;mockTime+=3;tick();assert(!active && enabled && !hookCount);
    simulateNoImage=false;
    choice=Light;sendEvent(5);assert(active && attached && !enabled);
    sendEvent(6);assert(!active && !attached && enabled);
    enabled=false;sendEvent(5);assert(!active && !enabled);
    enabled=true;studio=true;sendEvent(5);assert(!active && enabled);
    studio=false;stream=true;sendEvent(5);assert(!active && enabled);
    stream=false;sendEvent(5);assert(active);sendEvent(0);assert(!active && enabled);
    sendEvent(5);enabled=true;tick();assert(!active && !attached && enabled);
    sendEvent(5);mockTime+=3;simulateNoImage=true;tick();assert(!active && !attached && enabled);
    simulateNoImage=false;choice=Off;sendEvent(5);assert(!enabled && !hookCount);sendEvent(7);assert(enabled);
    choice=Compare;sendEvent(5);assert(testing && choice==Native);
    for(int j=0;j<6;j++){
        assert(current==sequence[j] && (current==Light)==attached);
        mockTime+=2; tick();metrics.total+=480;metrics.lag+=j;metrics.skipped+=j%2;
        mockTime+=8;tick();
    }
    assert(!active && !hookCount && enabled && !testing && report && rec);
    for(int k=0;k<3;k++)assert(totals[k].total==960 && totals[k].lag==5 && totals[k].skipped==1);
    assert(pendingReport && presentations==0 && [report containsString:@"Sem prévia"]);
    sendEvent(6);assert(pendingReport && presentations==0);
    rec=false;sendEvent(7);assert(!pendingReport && presentations==1);
    sendEvent(7);assert(presentations==1);
    rec=true;choice=Off;sendEvent(5);sendEvent(7);assert(presentations==1);
    choice=Compare;sendEvent(5);sendEvent(6);sendEvent(7);
    assert(presentations==2 && [report containsString:@"interrompida"]);
    puts("PASS: resultado em português, exibido uma só vez após parar, teste interrompido e gravação comum.");
    choice=Compare;sendEvent(5);sendEvent(8);assert(!active && enabled);
    choice=Light;sendEvent(5);sendEvent(27);assert(!active && !hookCount && enabled);
    sendEvent(5);studio=true;sendEvent(22);assert(!active && !hookCount && deferredRestore);
    studio=false;sendEvent(23);assert(enabled && !deferredRestore);
    sendEvent(5);sendEvent(36);assert(enabled && !active && !hookCount);
    obs_module_unload();assert(!callback);
    puts("PASS: carga, modo inativo, gravacao, parada, previa manual, Estudio, live, falha de miniatura, comparacao, troca de cena, pausa e encerramento.");
}}
