#import <UIKit/UIKit.h>
#import "BrhoBannerView.h"
#import "BrhoAnalyticsTracker.h"

static BOOL gWelcomeShownThisLaunch = NO;
static BOOL gRetryLoopActive = NO;

static BOOL BrhoIsEligibleHostApp(void) {
    NSString *bundleID = [[NSBundle mainBundle] bundleIdentifier] ?: @"";
    if (bundleID.length == 0) return NO;
    if ([bundleID hasPrefix:@"com.apple.springboard"] ||
        [bundleID hasPrefix:@"com.apple.backboardd"] ||
        [bundleID hasPrefix:@"com.apple.UIKit"] ||
        [bundleID hasPrefix:@"com.apple.assertiond"] ||
        [bundleID hasPrefix:@"com.apple.frontboard"]) {
        return NO;
    }
    return YES;
}

static BOOL BrhoIsValidVisibleWindow(UIWindow *w) {
    if (!w) return NO;
    if (w.hidden || w.alpha <= 0.01) return NO;
    if (w.bounds.size.width <= 0 || w.bounds.size.height <= 0) return NO;
    return YES;
}

static UIWindow *BrhoActiveKeyWindow(void) {
    UIWindow *foundWindow = nil;

    if (@available(iOS 13.0, *)) {
        // أولاً: البحث في المشاهد النشطة ForegroundActive
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if (scene.activationState == UISceneActivationStateForegroundActive &&
                [scene isKindOfClass:[UIWindowScene class]]) {
                UIWindowScene *windowScene = (UIWindowScene *)scene;
                for (UIWindow *w in windowScene.windows) {
                    if (w.isKeyWindow && BrhoIsValidVisibleWindow(w)) {
                        return w;
                    }
                }
                for (UIWindow *w in windowScene.windows) {
                    if (BrhoIsValidVisibleWindow(w)) {
                        foundWindow = w;
                        break;
                    }
                }
            }
            if (foundWindow) return foundWindow;
        }

        // ثانياً: البحث في المشاهد ForegroundInactive (أثناء انتقال الإقلاع)
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if (scene.activationState == UISceneActivationStateForegroundInactive &&
                [scene isKindOfClass:[UIWindowScene class]]) {
                UIWindowScene *windowScene = (UIWindowScene *)scene;
                for (UIWindow *w in windowScene.windows) {
                    if (BrhoIsValidVisibleWindow(w)) {
                        return w;
                    }
                }
            }
        }
    }

    UIWindow *legacyKey = [UIApplication sharedApplication].keyWindow;
    if (BrhoIsValidVisibleWindow(legacyKey)) {
        return legacyKey;
    }

    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        if (BrhoIsValidVisibleWindow(w)) {
            return w;
        }
    }

    return nil;
}

static void BrhoAttemptPresentBanner(NSInteger remainingAttempts) {
    if (!BrhoIsEligibleHostApp()) return;
    if (gWelcomeShownThisLaunch) {
        gRetryLoopActive = NO;
        return;
    }

    UIWindow *window = BrhoActiveKeyWindow();
    if (window) {
        gWelcomeShownThisLaunch = YES;
        gRetryLoopActive = NO;
        [BrhoBannerView showInWindow:window onSkipTapped:^{
            // عند الضغط على "تخطي" يدخل المستخدم للتطبيق مباشرة
        }];
        return;
    }

    if (remainingAttempts > 0) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            BrhoAttemptPresentBanner(remainingAttempts - 1);
        });
    } else {
        gRetryLoopActive = NO;
    }
}

static void BrhoStartLaunchSequence(void) {
    if (!BrhoIsEligibleHostApp()) return;

    // 1. تسجيل الزيارة في Supabase فوراً دون انتظار نافذة الواجهة
    [BrhoAnalyticsTracker trackAppLaunchIfNeeded];

    // 2. محاولة إظهار البنر الترحيبي مع إعادة المحاولة حتى تجهز نافذة التطبيق
    if (!gWelcomeShownThisLaunch && !gRetryLoopActive) {
        gRetryLoopActive = YES;
        BrhoAttemptPresentBanner(20); // يحاول لمدة تصل إلى 10 ثوانٍ حتى تجهز الواجهة
    }
}

%ctor {
    @autoreleasepool {
        if (!BrhoIsEligibleHostApp()) return;

        // تشغيل عند تفعيل التطبيق
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification
                                                          object:nil
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(NSNotification * _Nonnull note) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                BrhoStartLaunchSequence();
            });
        }];

        // تشغيل فوري عند ظهور أي نافذة رئيسية
        [[NSNotificationCenter defaultCenter] addObserverForName:UIWindowDidBecomeKeyNotification
                                                          object:nil
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(NSNotification * _Nonnull note) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                BrhoStartLaunchSequence();
            });
        }];

        // مسار احتياطي في حال تم حقن الدايلب بعد إقلاع التطبيق بالفعل
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            BrhoStartLaunchSequence();
        });
    }
}
