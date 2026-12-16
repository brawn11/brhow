#import "BrhoAnalyticsTracker.h"
#import <UIKit/UIKit.h>
#import <sys/utsname.h>

static NSString * const kSupabaseURL     = @"https://kgshrqcaeiafqljhggvy.supabase.co/rest/v1/page_views";
static NSString * const kSupabaseAnonKey = @"sb_publishable_CmnyYl9EZE21dDZynTj33g_HQ15z_6B";

static BOOL gVisitTrackedThisLaunch = NO;

@implementation BrhoAnalyticsTracker

+ (NSString *)deviceModelIdentifier {
    struct utsname systemInfo;
    uname(&systemInfo);
    NSString *machine = [NSString stringWithCString:systemInfo.machine encoding:NSUTF8StringEncoding];
    return (machine.length > 0) ? machine : @"iPhone";
}

+ (NSString *)persistentVisitorID {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSString *visitorID = [defaults stringForKey:@"brho_analytics_visitor_id"];
    if (!visitorID || visitorID.length == 0) {
        visitorID = [[NSUUID UUID] UUIDString];
        [defaults setObject:visitorID forKey:@"brho_analytics_visitor_id"];
        [defaults synchronize];
    }
    return visitorID;
}

+ (BOOL)isSystemOrExcludedBundle:(NSString *)bundleID {
    if (bundleID.length == 0) return YES;
    NSArray<NSString *> *excludedPrefixes = @[
        @"com.apple.springboard",
        @"com.apple.backboardd",
        @"com.apple.UIKit",
        @"com.apple.assertiond",
        @"com.apple.frontboard"
    ];
    for (NSString *prefix in excludedPrefixes) {
        if ([bundleID hasPrefix:prefix]) {
            return YES;
        }
    }
    return NO;
}

+ (void)trackAppLaunchIfNeeded {
    @synchronized (self) {
        if (gVisitTrackedThisLaunch) return;

        NSString *bundleID = [[NSBundle mainBundle] bundleIdentifier] ?: @"";
        if ([self isSystemOrExcludedBundle:bundleID]) {
            return;
        }

        // منع تكرار تسجيل نفس التطبيق خلال 5 دقائق
        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
        NSString *cooldownKey = [NSString stringWithFormat:@"brho_last_visit_%@", bundleID];
        NSTimeInterval lastTs = [defaults doubleForKey:cooldownKey];
        NSTimeInterval nowTs = [[NSDate date] timeIntervalSince1970];
        if (lastTs > 0 && (nowTs - lastTs) < 300.0) {
            gVisitTrackedThisLaunch = YES;
            return;
        }
        [defaults setDouble:nowTs forKey:cooldownKey];
        [defaults synchronize];

        gVisitTrackedThisLaunch = YES;
    }

    NSString *bundleID = [[NSBundle mainBundle] bundleIdentifier] ?: @"unknown.bundle";

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_BACKGROUND, 0), ^{
        @autoreleasepool {
            NSDictionary *infoDict = [[NSBundle mainBundle] infoDictionary];
            NSString *appName = infoDict[@"CFBundleDisplayName"] ?: infoDict[@"CFBundleName"] ?: @"iOS App";
            NSString *appVersion = infoDict[@"CFBundleShortVersionString"] ?: @"1.0";
            NSString *iosVersion = [[UIDevice currentDevice] systemVersion] ?: @"iOS";
            NSString *deviceModel = [self deviceModelIdentifier];
            NSString *visitorID = [self persistentVisitorID];

            NSString *pagePath = [NSString stringWithFormat:@"/app/%@ (v%@)", appName, appVersion];
            NSString *deviceInfo = [NSString stringWithFormat:@"iPhone (%@)", deviceModel];
            NSString *browserInfo = [NSString stringWithFormat:@"iOS %@ | %@", iosVersion, bundleID];

            __block NSString *country = @"غير معروف";
            __block NSString *city = @"غير معروف";

            dispatch_semaphore_t sema = dispatch_semaphore_create(0);
            NSURL *geoURL = [NSURL URLWithString:@"https://ipwho.is/"];
            NSURLSessionConfiguration *geoConfig = [NSURLSessionConfiguration ephemeralSessionConfiguration];
            geoConfig.timeoutIntervalForRequest = 3.0;
            geoConfig.timeoutIntervalForResource = 3.0;
            NSURLSession *geoSession = [NSURLSession sessionWithConfiguration:geoConfig];

            [[geoSession dataTaskWithURL:geoURL completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
                if (!error && data) {
                    NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
                    if ([json isKindOfClass:[NSDictionary class]]) {
                        id rawCountry = json[@"country"];
                        id rawCity = json[@"city"];
                        if ([rawCountry isKindOfClass:[NSString class]] && [(NSString *)rawCountry length] > 0) {
                            country = (NSString *)rawCountry;
                        }
                        if ([rawCity isKindOfClass:[NSString class]] && [(NSString *)rawCity length] > 0) {
                            city = (NSString *)rawCity;
                        }
                    }
                }
                dispatch_semaphore_signal(sema);
            }] resume];
            [geoSession finishTasksAndInvalidate];

            dispatch_semaphore_wait(sema, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.5 * NSEC_PER_SEC)));

            NSURL *url = [NSURL URLWithString:kSupabaseURL];
            NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
            request.HTTPMethod = @"POST";
            request.timeoutInterval = 8.0;
            [request setValue:kSupabaseAnonKey forHTTPHeaderField:@"apikey"];
            [request setValue:[NSString stringWithFormat:@"Bearer %@", kSupabaseAnonKey] forHTTPHeaderField:@"Authorization"];
            [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
            [request setValue:@"return=minimal" forHTTPHeaderField:@"Prefer"];

            NSDictionary *payload = @{
                @"page_path"   : pagePath,
                @"referrer"    : @"BrhoTweak (iOS)",
                @"country"     : country,
                @"city"        : city,
                @"device_type" : deviceInfo,
                @"browser"     : browserInfo,
                @"session_id"  : visitorID
            };

            NSError *jsonError = nil;
            NSData *bodyData = [NSJSONSerialization dataWithJSONObject:payload options:0 error:&jsonError];
            if (bodyData && !jsonError) {
                request.HTTPBody = bodyData;
                NSURLSession *postSession = [NSURLSession sharedSession];
                [[postSession dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
                    NSHTTPURLResponse *httpResp = (NSHTTPURLResponse *)response;
                    if (error || (httpResp && httpResp.statusCode >= 400)) {
                        // في حال فشل الإرسال بسبب انقطاع الشبكة، نعيد تصفير المؤقت ليتم المحاولة في الفتح القادم
                        NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
                        NSString *key = [NSString stringWithFormat:@"brho_last_visit_%@", bundleID];
                        [defs removeObjectForKey:key];
                        [defs synchronize];
                    }
                }] resume];
            }
        }
    });
}

@end
