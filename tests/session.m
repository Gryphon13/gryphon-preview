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
    assert(!hookCount && d==(choice==Smooth ? 2u : 6u) && s->width==640 && s->height==360 && cb==ingest && p==&slot);hookCount++;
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
