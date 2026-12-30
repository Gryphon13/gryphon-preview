// SPDX-License-Identifier: GPL-2.0-or-later
// All coordinates are local to the OBS content view, in points, top-down.
static bool safeCanvas(NSRect rect,NSSize main) {
    return rect.size.width>=240 && rect.size.height>=135 &&
        NSMinX(rect)>=0 && NSMinY(rect)>=0 &&
        NSMaxX(rect)<=main.width+1 && NSMaxY(rect)<=main.height+1 &&
        (rect.size.width<main.width*.98 || rect.size.height<main.height*.90);
}
static NSRect canvasForToolbar(NSSize main,NSRect zoom,NSRect enable) {
    if(NSIsEmptyRect(zoom)||NSIsEmptyRect(enable))return NSZeroRect;
    CGFloat x=NSMinX(zoom),y=NSMinY(zoom);
    NSRect r=NSMakeRect(x,0,round(2*(NSMidX(enable)-x)),y);
    if(!safeCanvas(r,main) || !NSPointInRect(NSMakePoint(NSMidX(enable),NSMidY(enable)),r)) return NSZeroRect;
    return r;
}
#ifndef GP_MOCK
// Read only the host's own AppKit view hierarchy. No system-wide AX client.
typedef struct {NSRect zoom,enable,disabled,source;} Anchors;
static NSRect localFrame(NSView *root,NSRect screen) {
    NSRect r=[root convertRect:[root.window convertRectFromScreen:screen] fromView:nil];
    if(!root.isFlipped)r.origin.y=NSHeight(root.bounds)-NSMaxY(r);
    return r;
}
static void anchorsIn(id obj,NSView *root,Anchors *a,int depth,int *budget) {
    if(!obj||depth>10||--(*budget)<0||(!NSIsEmptyRect(a->zoom)&&!NSIsEmptyRect(a->enable)))return;
    NSString *key=[obj respondsToSelector:@selector(accessibilityIdentifier)]?[obj accessibilityIdentifier]:nil;
    if(key.length && [obj respondsToSelector:@selector(accessibilityFrame)]) {
        if([key hasSuffix:@".contextContainer.contextSubContainer.contextSourceLabel"] ||
           [key hasSuffix:@".contextContainer.contextSubContainer.sourcePropertiesButton"])
            a->source=localFrame(root,[obj accessibilityFrame]);
        if([key hasSuffix:@".previewZoomOutButton"]) a->zoom=localFrame(root,[obj accessibilityFrame]);
        if([key hasSuffix:@".enablePreviewButton"]) a->enable=localFrame(root,[obj accessibilityFrame]);
        if([key hasSuffix:@".previewDisabledWidget"]) a->disabled=localFrame(root,[obj accessibilityFrame]);
        if([key containsString:@"Dock."] || [key containsString:@".statusbar"]) return;
    }
    if([obj respondsToSelector:@selector(accessibilityChildren)]) {
        for(id child in [obj accessibilityChildren]){
            if(*budget<=0) break;
            if(child!=obj)anchorsIn(child,root,a,depth+1,budget);
        }
    }
}
static NSView *mainContent(void) {
    id native=(__bridge id)obs_frontend_get_main_window_handle();
    if([native isKindOfClass:NSView.class])return [native window].contentView;
    if([native isKindOfClass:NSWindow.class])return [native contentView];
    return nil;
}
static NSRect originalZoom,originalSource;
static void rememberToolbar(void) {
    NSView *root=mainContent();
    Anchors a={0};int budget=70;
    if(root)anchorsIn(root,root,&a,0,&budget);
    if(root && NSIsEmptyRect(a.zoom)) { budget=70;anchorsIn(root.window,root,&a,0,&budget); }
    originalZoom=a.zoom;originalSource=a.source;
}
static NSRect canvasRect(NSView *root,bool verbose) {
    if(!root || !root.window)return NSZeroRect;
    Anchors a={0};int budget=90;
    anchorsIn(root,root,&a,0,&budget);
    if(NSIsEmptyRect(a.enable)) {budget=90;anchorsIn(root.window,root,&a,0,&budget);}
    if(NSIsEmptyRect(a.zoom) && !NSIsEmptyRect(originalZoom)){
        a.zoom=originalZoom;
        if(!NSIsEmptyRect(a.source)&&!NSIsEmptyRect(originalSource))
            a.zoom.origin.y+=NSMinY(a.source)-NSMinY(originalSource);
    }
    NSSize size=root.bounds.size;
    NSRect result=safeCanvas(a.disabled,size)?a.disabled:canvasForToolbar(size,a.zoom,a.enable);
    if(verbose) LOG("Área %.0fx%.0f, zoom %.0f,%.0f, centro %.0f,%.0f, área útil %.0fx%.0f",
        size.width,size.height,NSMinX(a.zoom),NSMinY(a.zoom),NSMidX(a.enable),NSMidY(a.enable),NSWidth(result),NSHeight(result));
    if(!root.isFlipped && !NSIsEmptyRect(result)) result.origin.y=size.height-NSMaxY(result);
    return result;
}
#endif
