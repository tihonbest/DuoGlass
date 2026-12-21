#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <math.h>
#import "MotionEngine.h"
#import "FoldRenderer.h"

static DGMotionEngine *gMotion = nil;
static DGFoldRenderer *gRenderer = nil;
static UIWindow *gHostWindow = nil;
static BOOL gOverlayVisible = NO;
static CFTimeInterval gLastCapture = 0;

static UIImage *DGCaptureWindow(UIWindow *window) {
    if (!window || window.bounds.size.width < 1 || window.bounds.size.height < 1) return nil;
    UIGraphicsBeginImageContextWithOptions(window.bounds.size, YES, UIScreen.mainScreen.scale);
    BOOL captured=[window drawViewHierarchyInRect:window.bounds afterScreenUpdates:NO];
    UIImage *image=UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return captured ? image : nil;
}

static void DGSetOverlayVisible(BOOL visible) {
    if (!gRenderer || !gHostWindow) return;
    if (visible && !gOverlayVisible) {
        gRenderer.view.frame=gHostWindow.bounds;
        [gHostWindow addSubview:gRenderer.view];
        gOverlayVisible=YES;
    } else if (!visible && gOverlayVisible) {
        [gRenderer.view removeFromSuperview];
        gOverlayVisible=NO;
    }
}

static void DGHandleMotionAngle(CGFloat angle) {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ DGHandleMotionAngle(angle); });
        return;
    }
    if (!gHostWindow || !gRenderer) return;

    if (fabs(angle) < 1.0) {
        DGSetOverlayVisible(NO);
        CFTimeInterval now=CACurrentMediaTime();
        if (now-gLastCapture > 0.45) {
            UIImage *snapshot=DGCaptureWindow(gHostWindow);
            if (snapshot) [gRenderer updateSnapshot:snapshot];
            gLastCapture=now;
        }
        return;
    }

    if (!gRenderer.texture) {
        UIImage *snapshot=DGCaptureWindow(gHostWindow);
        if (snapshot) [gRenderer updateSnapshot:snapshot];
    }
    gRenderer.angleDegrees=angle;
    DGSetOverlayVisible(YES);
}

static void DGInstall(void) {
    if (gMotion) return;
    UIApplication *app=UIApplication.sharedApplication;
    UIWindow *window=app.keyWindow;
    if (!window) {
        for (UIWindow *candidate in app.windows) {
            if (!candidate.hidden && candidate.alpha>0.01) { window=candidate; break; }
        }
    }
    if (!window) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(0.75*NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ DGInstall(); });
        return;
    }

    gHostWindow=window;
    gRenderer=[[DGFoldRenderer alloc] initWithFrame:window.bounds];
    if (!gRenderer) {
        NSLog(@"[DuoGlass] Metal renderer unavailable; stopping initialization.");
        return;
    }
    UIImage *initial=DGCaptureWindow(window);
    if (initial) [gRenderer updateSnapshot:initial];

    gMotion=[DGMotionEngine new];
    gMotion.angleHandler=^(CGFloat angle){ DGHandleMotionAngle(angle); };
    if (!gMotion.available) {
        NSLog(@"[DuoGlass] Core Motion device motion is unavailable.");
        gMotion=nil;
        return;
    }
    [gMotion start];
    NSLog(@"[DuoGlass] Motion-driven fold prototype active in SpringBoard.");
}

%ctor {
    @autoreleasepool {
        if ([NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.apple.springboard"]) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification
                                                                    object:nil
                                                                     queue:NSOperationQueue.mainQueue
                                                                usingBlock:^(__unused NSNotification *note) {
                    if (!gMotion) DGInstall();
                }];
                DGInstall();
            });
        }
    }
}
