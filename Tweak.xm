#import <UIKit/UIKit.h>
#import "BrhoBannerView.h"
#import "BrhoAnalyticsTracker.h"

@interface BrhoTopOverlayWindow : UIWindow
@end

@implementation BrhoTopOverlayWindow
@end

@interface BrhoTopOverlayController : UIViewController
@end

@implementation BrhoTopOverlayController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor clearColor];
    self.view.userInteractionEnabled = NO;
}

- (BOOL)shouldAutorotate {
    return YES;
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    return UIInterfaceOrientationMaskAll;
}

@end

static BOOL gWelcomeShownThisLaunch = NO;
static BrhoTopOverlayWindow *gOverlayWindow = nil;
static dispatch_source_t gLaunchPollTimer = nil;
static NSInteger gPollAttempts = 0;

static BOOL BrhoIsEligibleHostApp(void) {
    NSBundle *mainBundle = [NSBundle mainBundle];
    if (!mainBundle) return NO;

    // استبعاد إضافات التطبيقات (Widgets / Extensions) لمنع تعليقها
    NSString *bundlePath = mainBundle.bundlePath ?: @"";
    if ([bundlePath hasSuffix:@".appex"]) {
        return NO;
    }

    NSString *bundleID = mainBundle.bundleIdentifier ?: @"";
    if (bundleID.length == 0) return NO;

    if ([bundleID hasPrefix:@"com.apple.springboard"] ||
        [bundleID hasPrefix:@"com.apple.backboardd"] ||
        [bundleID hasPrefix:@"com.apple.UIKit"] ||
        [bundleID hasPrefix:@"com.apple.assertiond"] ||
        [bundleID hasPrefix:@"com.apple.frontboard"] ||
        [bundleID hasPrefix:@"com.apple.WebKit"]) {
        return NO;
    }
    return YES;
}

static BOOL BrhoIsValidHostWindow(UIWindow *w) {
    if (!w || [w isKindOfClass:[BrhoTopOverlayWindow class]]) return NO;
    if (w.hidden || w.alpha <= 0.01) return NO;
    if (w.bounds.size.width <= 0 || w.bounds.size.height <= 0) return NO;
    return YES;
}

static UIWindowScene *BrhoFindActiveWindowScene(void) API_AVAILABLE(ios(13.0)) {
    UIApplication *app = [UIApplication sharedApplication];
    if (!app) return nil;

    UIWindowScene *inactiveScene = nil;
    for (UIScene *scene in app.connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        UIWindowScene *windowScene = (UIWindowScene *)scene;

        if (windowScene.activationState == UISceneActivationStateForegroundActive) {
            return windowScene;
        }
        if (windowScene.activationState == UISceneActivationStateForegroundInactive && !inactiveScene) {
            inactiveScene = windowScene;
        }
        if (!inactiveScene && windowScene.windows.count > 0) {
            inactiveScene = windowScene;
        }
    }
    return inactiveScene;
}

static BOOL BrhoHasReadyHostUI(void) {
    UIApplication *app = [UIApplication sharedApplication];
    if (!app) return NO;

    if (@available(iOS 13.0, *)) {
        UIWindowScene *scene = BrhoFindActiveWindowScene();
        if (scene) {
            for (UIWindow *w in scene.windows) {
                if (BrhoIsValidHostWindow(w)) return YES;
            }
            if (scene.activationState == UISceneActivationStateForegroundActive) {
                return YES;
            }
        }
    }

    if (BrhoIsValidHostWindow(app.keyWindow)) return YES;
    for (UIWindow *w in app.windows) {
        if (BrhoIsValidHostWindow(w)) return YES;
    }
    return NO;
}

static void BrhoRestoreHostAppFocus(void) {
    UIApplication *app = [UIApplication sharedApplication];
    if (!app) return;

    if (@available(iOS 13.0, *)) {
        for (UIScene *scene in app.connectedScenes) {
            if ([scene isKindOfClass:[UIWindowScene class]]) {
                UIWindowScene *ws = (UIWindowScene *)scene;
                for (UIWindow *w in ws.windows) {
                    if (BrhoIsValidHostWindow(w)) {
                        [w makeKeyWindow];
                        return;
                    }
                }
            }
        }
    }

    for (UIWindow *w in app.windows) {
        if (BrhoIsValidHostWindow(w)) {
            [w makeKeyWindow];
            return;
        }
    }
}

static void BrhoDismissOverlayWindow(void) {
    if (gOverlayWindow) {
        gOverlayWindow.hidden = YES;
        if (@available(iOS 13.0, *)) {
            gOverlayWindow.windowScene = nil;
        }
        gOverlayWindow = nil;
    }
    BrhoRestoreHostAppFocus();
}

static void BrhoKeepOverlayOnTop(void) {
    if (gOverlayWindow && !gOverlayWindow.hidden) {
        gOverlayWindow.windowLevel = UIWindowLevelAlert + 1000.0;
        if (!gOverlayWindow.isKeyWindow) {
            [gOverlayWindow makeKeyAndVisible];
        }
    }
}

static void BrhoStopPollingTimer(void) {
    if (gLaunchPollTimer) {
        dispatch_source_cancel(gLaunchPollTimer);
        gLaunchPollTimer = nil;
    }
}

static BOOL BrhoPresentTopOverlayBanner(void) {
    if (gOverlayWindow != nil) return YES;
    if (!BrhoHasReadyHostUI()) return NO;

    UIApplication *app = [UIApplication sharedApplication];
    BrhoTopOverlayWindow *overlay = nil;

    if (@available(iOS 13.0, *)) {
        UIWindowScene *scene = BrhoFindActiveWindowScene();
        if (scene) {
            overlay = [[BrhoTopOverlayWindow alloc] initWithWindowScene:scene];
        }
    }

    if (!overlay) {
        CGRect screenBounds = [UIScreen mainScreen].bounds;
        if (screenBounds.size.width <= 0 || screenBounds.size.height <= 0) return NO;
        overlay = [[BrhoTopOverlayWindow alloc] initWithFrame:screenBounds];
    }

    overlay.backgroundColor = [UIColor clearColor];
    overlay.windowLevel = UIWindowLevelAlert + 1000.0;
    overlay.rootViewController = [[BrhoTopOverlayController alloc] init];

    gOverlayWindow = overlay;
    [overlay makeKeyAndVisible];

    [BrhoBannerView showInWindow:overlay onSkipTapped:^{
        BrhoDismissOverlayWindow();
    }];

    return YES;
}

static void BrhoStartLaunchSequence(void) {
    if (!BrhoIsEligibleHostApp()) {
        BrhoStopPollingTimer();
        return;
    }

    if (![UIApplication sharedApplication]) return;

    // 1. تسجيل الزيارة في Supabase فوراً دون انتظار نافذة الواجهة
    [BrhoAnalyticsTracker trackAppLaunchIfNeeded];

    // 2. إظهار نافذة الترحيب المستقلة فوق جميع طبقات التطبيق
    if (!gWelcomeShownThisLaunch) {
        if (BrhoPresentTopOverlayBanner()) {
            gWelcomeShownThisLaunch = YES;
            BrhoStopPollingTimer();
        }
    } else {
        BrhoKeepOverlayOnTop();
        BrhoStopPollingTimer();
    }
}

static void BrhoStartLaunchMonitor(void) {
    if (gLaunchPollTimer || gWelcomeShownThisLaunch) return;

    gPollAttempts = 0;
    gLaunchPollTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(gLaunchPollTimer,
                              dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)),
                              (uint64_t)(0.4 * NSEC_PER_SEC),
                              (uint64_t)(0.1 * NSEC_PER_SEC));

    dispatch_source_set_event_handler(gLaunchPollTimer, ^{
        gPollAttempts++;
        BrhoStartLaunchSequence();

        // يراقب حتى 24 ثانية (60 محاولة) لدعم الألعاب والتطبيقات بطيئة الإقلاع
        if (gWelcomeShownThisLaunch || gPollAttempts >= 60) {
            BrhoStopPollingTimer();
        }
    });

    dispatch_resume(gLaunchPollTimer);
}

%ctor {
    @autoreleasepool {
        if (!BrhoIsEligibleHostApp()) return;

        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        NSOperationQueue *mainQ = [NSOperationQueue mainQueue];

        NSArray<NSString *> *launchNotifications = @[
            UIApplicationDidFinishLaunchingNotification,
            UIApplicationDidBecomeActiveNotification,
            @"UISceneDidActivateNotification"
        ];

        for (NSString *notif in launchNotifications) {
            [nc addObserverForName:notif
                            object:nil
                             queue:mainQ
                        usingBlock:^(NSNotification * _Nonnull note) {
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    BrhoStartLaunchSequence();
                });
            }];
        }

        // إبقاء البنر في المقدمة دائماً إذا أنشأ التطبيق نافذة جديدة بعد الإقلاع
        NSArray<NSString *> *windowNotifications = @[
            UIWindowDidBecomeKeyNotification,
            UIWindowDidBecomeVisibleNotification
        ];

        for (NSString *notif in windowNotifications) {
            [nc addObserverForName:notif
                            object:nil
                             queue:mainQ
                        usingBlock:^(NSNotification * _Nonnull note) {
                if (gOverlayWindow && note.object != gOverlayWindow) {
                    BrhoKeepOverlayOnTop();
                } else if (!gWelcomeShownThisLaunch) {
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                        BrhoStartLaunchSequence();
                    });
                }
            }];
        }

        // تشغيل فوري ومؤقت استطلاع يضمن العمل مع جميع التطبيقات المحقونة
        dispatch_async(dispatch_get_main_queue(), ^{
            BrhoStartLaunchSequence();
            BrhoStartLaunchMonitor();
        });
    }
}
