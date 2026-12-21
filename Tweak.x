#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>

static NSString * const kDuoGlassLogPrefix = @"[DuoGlass]";
static UIVisualEffectView *gDuoGlassOverlay = nil;
static BOOL gDuoGlassTransitionInProgress = NO;
static BOOL gDuoGlassEnabled = YES;

// Prototype tuning. These are intentionally conservative for the first
// device build; the final timing must be tuned on real iOS 15 hardware.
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

    // iOS 15 still exposes windows on UIApplication. Prefer the key window,
    // then fall back to the highest-level visible SpringBoard window.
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

static void DuoGlassRemoveOverlay(void) {
    if (!gDuoGlassOverlay) {
        gDuoGlassTransitionInProgress = NO;
        return;
    }

    [gDuoGlassOverlay.layer removeAllAnimations];
    [gDuoGlassOverlay removeFromSuperview];
    gDuoGlassOverlay = nil;
    gDuoGlassTransitionInProgress = NO;
}

static void DuoGlassPresentOverlay(void) {
    if (!gDuoGlassEnabled || !NSThread.isMainThread) {
        return;
    }

    UIWindow *window = DuoGlassSpringBoardWindow();
    if (!window) {
        NSLog(@"%@ No suitable SpringBoard window; skipping transition overlay.", kDuoGlassLogPrefix);
        return;
    }

    // A rapid second transition should replace the previous effect rather
    // than stacking blur views.
    if (gDuoGlassOverlay) {
        DuoGlassRemoveOverlay();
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
    gDuoGlassTransitionInProgress = YES;
    [window addSubview:overlay];

    [UIView animateWithDuration:kDuoGlassFadeInDuration
                          delay:0.0
                        options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionBeginFromCurrentState
                     animations:^{
        overlay.alpha = kDuoGlassPeakAlpha;
    } completion:^(BOOL finished) {
        if (gDuoGlassOverlay != overlay) {
            return;
        }

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
                                     (int64_t)(kDuoGlassHoldDuration * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            if (gDuoGlassOverlay != overlay) {
                return;
            }

            [UIView animateWithDuration:kDuoGlassFadeOutDuration
                                  delay:0.0
                                options:UIViewAnimationOptionCurveEaseInOut | UIViewAnimationOptionBeginFromCurrentState
                             animations:^{
                overlay.alpha = 0.0;
            } completion:^(BOOL fadeFinished) {
                if (gDuoGlassOverlay == overlay) {
                    DuoGlassRemoveOverlay();
                }
            }];
        });
    }];
}

static void DuoGlassScheduleOverlay(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        DuoGlassPresentOverlay();
    });
}

%group DuoGlassTransitionHooks

%hook SBMainWorkspaceTransitionRequest
- (void)setEventLabel:(NSString *)label {
    if ([label isKindOfClass:[NSString class]]) {
        // Keep this state only for diagnostics/future direction-specific tuning.
        if ([label containsString:@"ActivateApplication"] ||
            [label containsString:@"LaunchApplication"]) {
            NSLog(@"%@ app activation transition detected", kDuoGlassLogPrefix);
        } else if ([label containsString:@"DeactivateApplication"] ||
                   [label containsString:@"Home"]) {
            NSLog(@"%@ app deactivation transition detected", kDuoGlassLogPrefix);
        }
    }
    %orig;
}
%end

%hook SBMainWorkspace
- (void)executeTransitionRequest:(id)request {
    // Schedule before the original transition begins. On iOS 15 the overlay
    // may only be visible during the SpringBoard-owned portion of the morph;
    // this hook is a prototype integration point, not a guarantee of full
    // cross-process coverage.
    DuoGlassScheduleOverlay();
    %orig;
}
%end

%end

%ctor {
    @autoreleasepool {
        if (NSClassFromString(@"SBMainWorkspace") &&
            NSClassFromString(@"SBMainWorkspaceTransitionRequest")) {
            %init(DuoGlassTransitionHooks);
            NSLog(@"%@ loaded (iOS %@)", kDuoGlassLogPrefix,
                  [[UIDevice currentDevice] systemVersion]);
        } else {
            NSLog(@"%@ required SpringBoard classes were not found; hooks not installed.",
                  kDuoGlassLogPrefix);
        }
    }
}
