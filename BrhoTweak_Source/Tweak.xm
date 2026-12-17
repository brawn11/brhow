#import <UIKit/UIKit.h>
#import "BrhoBannerView.h"
#import "BrhoVisitTracker.h"

static BOOL gWelcomeShownThisLaunch = NO;
static NSInteger gBannerRetryCount = 0;

static UIWindow *BrhoActiveKeyWindow(void) {
    UIWindow *foundWindow = nil;
    if (@available(iOS 13.0, *)) {
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if (scene.activationState == UISceneActivationStateForegroundActive &&
                [scene isKindOfClass:[UIWindowScene class]]) {
                UIWindowScene *windowScene = (UIWindowScene *)scene;
                for (UIWindow *w in windowScene.windows) {
                    if (!w.hidden && w.windowLevel == UIWindowLevelNormal && w.isKeyWindow) {
                        foundWindow = w;
                        break;
                    }
                }
                if (!foundWindow) {
                    for (UIWindow *w in windowScene.windows) {
                        if (!w.hidden && w.windowLevel == UIWindowLevelNormal) {
                            foundWindow = w;
                            break;
                        }
                    }
                }
                if (!foundWindow && windowScene.windows.count > 0) {
                    foundWindow = windowScene.windows.firstObject;
                }
            }
            if (foundWindow) break;
        }
    }
    if (!foundWindow) {
        foundWindow = [UIApplication sharedApplication].keyWindow;
    }
    return foundWindow;
}

static void BrhoTryShowWelcomeBanner(void) {
    if (gWelcomeShownThisLaunch) return;

    UIWindow *window = BrhoActiveKeyWindow();
    if (!window) {
        if (gBannerRetryCount < 6) {
            gBannerRetryCount++;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                BrhoTryShowWelcomeBanner();
            });
        }
        return;
    }

    gWelcomeShownThisLaunch = YES;
    gBannerRetryCount = 0;

    // الرسالة الترحيبية فقط — عند الضغط على "تخطي" يُفتح التطبيق مباشرة بدون أي قفل اشتراك
    [BrhoBannerView showInWindow:window onSkipTapped:nil];
}

%ctor {
    @autoreleasepool {
        NSBundle *mainBundle = [NSBundle mainBundle];
        if ([mainBundle.bundlePath hasSuffix:@".appex"]) {
            return;
        }
        NSString *bundleID = mainBundle.bundleIdentifier;
        if ([bundleID isEqualToString:@"com.apple.springboard"]) {
            return;
        }

        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification
                                                          object:nil
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(NSNotification * _Nonnull note) {
            // 1) تسجيل الزيارة تلقائياً في Supabase (يتكامل مع dashboard.html و setup.sql)
            [[BrhoVisitTracker sharedTracker] recordVisitIfNeeded];

            // 2) عرض الرسالة الترحيبية مرة واحدة عند فتح التطبيق
            if (!gWelcomeShownThisLaunch) {
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    BrhoTryShowWelcomeBanner();
                });
            }
        }];
    }
}
