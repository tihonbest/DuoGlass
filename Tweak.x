#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

static NSString * const kDuoGlassLogPrefix = @"[DuoGlass]";
static UIVisualEffectView *gDuoGlassOverlay = nil;
static BOOL gDuoGlassEnabled = YES;

static const NSTimeInterval kDuoGlassFadeInDuration = 0.10;
static const NSTimeInterval kDuoGlassHoldDuration = 0.08;
static const NSTimeInterval kDuoGlassFadeOutDuration = 0.24;
static const CGFloat kDuoGlassPeakAlpha = 0.92;

@interface SBMainWorkspace : NSObject
- (void)executeTransitionRequest:(id)request;
@end

@interface SBMainWorkspaceTransitionRequest : NSObject
- (void)setEventLabel:(NSString *)label;
@end

static UIWindow *DuoGlassSpringBoardWindow(void) {
    UIApplication *application = [UIApplication sharedApplication];

    UIWindow *keyWindow = application.keyWindow;
    if (keyWindow && !keyWindow.hidden && keyWindow.alpha > 0.01) {
        return keyWindow;
    }

    UIWindow *candidate = nil;
    for (UIWindow *window in application.windows) {
        if (window.hidden || window.alpha <= 0.01 || window.bounds.size.width < 1.0) {
            continue;
        }
        if (!candidate || window.windowLevel >= candidate.windowLevel) {
            candidate = window;
        }
    }
    return candidate;
}

static void DuoGlassRemoveOverlay(UIVisualEffectView *overlay) {
    if (!overlay) return;

    [overlay.layer removeAllAnimations];
    [overlay removeFromSuperview];

    if (gDuoGlassOverlay == overlay) {
        gDuoGlassOverlay = nil;
    }
}

static void DuoGlassPresentOverlay(void) {
    if (!gDuoGlassEnabled) return;

    UIWindow *window = DuoGlassSpringBoardWindow();
    if (!window) {
        NSLog(@"%@ No visible SpringBoard window; transition effect skipped.", kDuoGlassLogPrefix);
        return;
    }

    if (gDuoGlassOverlay) {
        DuoGlassRemoveOverlay(gDuoGlassOverlay);
    }

    UIBlurEffect *blur = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterial];
    UIVisualEffectView *overlay = [[UIVisualEffectView alloc] initWithEffect:blur];
    overlay.frame = window.bounds;
    overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    overlay.alpha = 0.0;
    overlay.userInteractionEnabled = NO;
    overlay.accessibilityElementsHidden = YES;
    overlay.tag = 0xD060;

    gDuoGlassOverlay = overlay;
    [window addSubview:overlay];

    [UIView animateWithDuration:kDuoGlassFadeInDuration
                          delay:0.0
                        options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionBeginFromCurrentState
                     animations:^{
        overlay.alpha = kDuoGlassPeakAlpha;
    } completion:^(BOOL finished) {
        if (gDuoGlassOverlay != overlay) return;

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
                                     (int64_t)(kDuoGlassHoldDuration * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            if (gDuoGlassOverlay != overlay) return;

            [UIView animateWithDuration:kDuoGlassFadeOutDuration
                                  delay:0.0
                                options:UIViewAnimationOptionCurveEaseInOut | UIViewAnimationOptionBeginFromCurrentState
                             animations:^{
                overlay.alpha = 0.0;
            } completion:^(BOOL fadeFinished) {
                DuoGlassRemoveOverlay(overlay);
            }];
        });
    }];
}

static void DuoGlassPresentBeforeTransition(void) {
    // executeTransitionRequest is expected to be called on SpringBoard's main
    // thread. Run synchronously there so the view is installed before %orig
    // starts the workspace transition; dispatch only as a defensive fallback.
    if (NSThread.isMainThread) {
        DuoGlassPresentOverlay();
    } else {
        dispatch_async(dispatch_get_main_queue(), ^{
            DuoGlassPresentOverlay();
        });
    }
}

%group DuoGlassWorkspaceHooks
%hook SBMainWorkspace
- (void)executeTransitionRequest:(id)request {
    DuoGlassPresentBeforeTransition();
    %orig;
}
%end
%end

%group DuoGlassRequestHooks
%hook SBMainWorkspaceTransitionRequest
- (void)setEventLabel:(NSString *)label {
    if ([label isKindOfClass:[NSString class]]) {
        if ([label containsString:@"ActivateApplication"] ||
            [label containsString:@"LaunchApplication"] ||
            [label containsString:@"OpenApplication"]) {
            NSLog(@"%@ app-open transition: %@", kDuoGlassLogPrefix, label);
        } else if ([label containsString:@"DeactivateApplication"] ||
                   [label containsString:@"DismissSwitcher"] ||
                   [label containsString:@"Home"]) {
            NSLog(@"%@ app-close transition: %@", kDuoGlassLogPrefix, label);
        }
    }
    %orig;
}
%end
%end

%ctor {
    @autoreleasepool {
        if (NSClassFromString(@"SBMainWorkspace")) {
            %init(DuoGlassWorkspaceHooks);
            NSLog(@"%@ workspace hook installed.", kDuoGlassLogPrefix);
        } else {
            NSLog(@"%@ SBMainWorkspace is unavailable; workspace hook skipped.", kDuoGlassLogPrefix);
        }

        if (NSClassFromString(@"SBMainWorkspaceTransitionRequest")) {
            %init(DuoGlassRequestHooks);
        } else {
            NSLog(@"%@ transition-request class unavailable; diagnostic hook skipped.", kDuoGlassLogPrefix);
        }

        NSLog(@"%@ loaded on iOS %@.", kDuoGlassLogPrefix,
              [[UIDevice currentDevice] systemVersion]);
    }
}
