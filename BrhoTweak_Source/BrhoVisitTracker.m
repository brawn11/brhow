#import "BrhoVisitTracker.h"
#import <UIKit/UIKit.h>

// إعدادات الربط الموحدة مع config.js و setup.sql و dashboard.html
static NSString * const kBrhoSupabaseURL = @"https://kgshrqcaeiafqljhggvy.supabase.co";
static NSString * const kBrhoSupabaseAnonKey = @"sb_publishable_CmnyYl9EZE21dDZynTj33g_HQ15z_6B";
static NSString * const kBrhoSupabaseTable = @"page_views";

// يجب أن يطابق هذا النص الفلتر داخل dashboard.html حرفياً
static NSString * const kBrhoReferrerValue = @"BrhoTweak (iOS)";

// رابط قناة التليجرام
static NSString * const kBrhoTelegramWebURL = @"https://t.me/+9R6AdlJ26cNlZWFk";
static NSString * const kBrhoTelegramDeepLinkURL = @"tg://join?invite=9R6AdlJ26cNlZWFk";

// مفاتيح الجلسة ومنع التكرار (مطابقة لفترة 5 دقائق في tracker.js)
static NSString * const kBrhoSessionIDKey = @"_brho_analytics_sid";
static NSString * const kBrhoLastVisitTSKey = @"_brho_analytics_last_visit_ts";
static const NSTimeInterval kBrhoCooldownSeconds = 300.0;

@interface BrhoVisitTracker ()
@property (nonatomic, assign) BOOL isSending;
@end

@implementation BrhoVisitTracker

+ (instancetype)sharedTracker {
    static BrhoVisitTracker *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[self alloc] init];
    });
    return instance;
}

- (NSString *)brandName {
    return @"BRHO VIP";
}

- (NSString *)telegramChannelURLString {
    return kBrhoTelegramWebURL;
}

- (NSString *)telegramDeepLinkURLString {
    return kBrhoTelegramDeepLinkURL;
}

- (NSString *)supabaseURLString {
    return kBrhoSupabaseURL;
}

- (NSString *)supabaseAnonKey {
    return kBrhoSupabaseAnonKey;
}

- (void)openTelegramChannel {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIApplication *app = [UIApplication sharedApplication];
        NSURL *tgWebURL = [NSURL URLWithString:self.telegramChannelURLString];
        NSURL *tgAppURL = [NSURL URLWithString:self.telegramDeepLinkURLString];

        if (tgAppURL && [app canOpenURL:tgAppURL]) {
            [app openURL:tgAppURL options:@{} completionHandler:^(BOOL success) {
                if (!success && tgWebURL) {
                    [app openURL:tgWebURL options:@{} completionHandler:nil];
                }
            }];
        } else if (tgWebURL) {
            [app openURL:tgWebURL options:@{} completionHandler:nil];
        }
    });
}

- (NSString *)persistentSessionID {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSString *sid = [defaults stringForKey:kBrhoSessionIDKey];
    if (![sid isKindOfClass:[NSString class]] || sid.length == 0) {
        sid = [[[NSUUID UUID] UUIDString] lowercaseString];
        [defaults setObject:sid forKey:kBrhoSessionIDKey];
        [defaults synchronize];
    }
    return sid;
}

- (NSString *)currentAppPagePath {
    NSBundle *bundle = [NSBundle mainBundle];
    NSString *bundleID = [bundle bundleIdentifier];
    if (![bundleID isKindOfClass:[NSString class]] || bundleID.length == 0) {
        bundleID = @"unknown.app";
    }

    NSString *displayName = [bundle objectForInfoDictionaryKey:@"CFBundleDisplayName"];
    if (![displayName isKindOfClass:[NSString class]] || displayName.length == 0) {
        displayName = [bundle objectForInfoDictionaryKey:@"CFBundleName"];
    }
    if ([displayName isKindOfClass:[NSString class]]) {
        displayName = [displayName stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    } else {
        displayName = @"";
    }

    if (displayName.length > 0 && [displayName caseInsensitiveCompare:bundleID] != NSOrderedSame) {
        return [NSString stringWithFormat:@"/ios/%@ (%@)", displayName, bundleID];
    }
    return [NSString stringWithFormat:@"/ios/%@", bundleID];
}

- (void)recordVisitIfNeeded {
    if (kBrhoSupabaseURL.length == 0 || [kBrhoSupabaseURL containsString:@"YOUR_PROJECT_ID"]) {
        return;
    }

    @synchronized (self) {
        if (self.isSending) {
            return;
        }
        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
        NSTimeInterval lastVisit = [defaults doubleForKey:kBrhoLastVisitTSKey];
        NSTimeInterval now = [[NSDate date] timeIntervalSince1970];
        if (lastVisit > 0 && now >= lastVisit && (now - lastVisit) < kBrhoCooldownSeconds) {
            return;
        }
        self.isSending = YES;
    }

    // قراءة خصائص UIDevice بأمان على الخيط الرئيسي
    void (^collectAndSend)(void) = ^{
        UIDevice *device = [UIDevice currentDevice];
        NSString *deviceType = @"جوال";
        UIUserInterfaceIdiom idiom = device.userInterfaceIdiom;
        if (idiom == UIUserInterfaceIdiomPad) {
            deviceType = @"جهاز لوحي";
        } else if (@available(iOS 14.0, *)) {
            if (idiom == UIUserInterfaceIdiomMac) {
                deviceType = @"كمبيوتر";
            }
        }

        NSString *model = (device.model.length > 0) ? device.model : @"iPhone";
        NSString *sysVer = (device.systemVersion.length > 0) ? device.systemVersion : @"";
        NSString *osInfo = (sysVer.length > 0)
            ? [NSString stringWithFormat:@"%@ • iOS %@", model, sysVer]
            : model;

        NSString *pagePath = [self currentAppPagePath];
        NSString *sessionID = [self persistentSessionID];

        [self fetchGeoAndPostVisitWithPagePath:pagePath
                                   deviceType:deviceType
                                       osInfo:osInfo
                                    sessionID:sessionID];
    };

    if ([NSThread isMainThread]) {
        collectAndSend();
    } else {
        dispatch_async(dispatch_get_main_queue(), collectAndSend);
    }
}

- (void)fetchGeoAndPostVisitWithPagePath:(NSString *)pagePath
                              deviceType:(NSString *)deviceType
                                  osInfo:(NSString *)osInfo
                               sessionID:(NSString *)sessionID {
    NSURL *geoURL = [NSURL URLWithString:@"https://ipapi.co/json/"];
    NSMutableURLRequest *geoRequest = [NSMutableURLRequest requestWithURL:geoURL
                                                              cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                          timeoutInterval:6.0];
    [geoRequest setValue:@"BrhoTweak/3.0 (iOS)" forHTTPHeaderField:@"User-Agent"];

    __weak typeof(self) weakSelf = self;
    [[[NSURLSession sharedSession] dataTaskWithRequest:geoRequest
                                     completionHandler:^(NSData * _Nullable data, NSURLResponse * _Nullable response, NSError * _Nullable error) {
        NSString *country = @"غير معروف";
        NSString *city = @"غير معروف";

        NSHTTPURLResponse *httpGeo = [response isKindOfClass:[NSHTTPURLResponse class]] ? (NSHTTPURLResponse *)response : nil;
        if (!error && data && (!httpGeo || (httpGeo.statusCode >= 200 && httpGeo.statusCode < 300))) {
            id jsonObj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if ([jsonObj isKindOfClass:[NSDictionary class]]) {
                id rawCountry = jsonObj[@"country_name"];
                id rawCity = jsonObj[@"city"];
                if ([rawCountry isKindOfClass:[NSString class]] && [(NSString *)rawCountry length] > 0) {
                    country = rawCountry;
                }
                if ([rawCity isKindOfClass:[NSString class]] && [(NSString *)rawCity length] > 0) {
                    city = rawCity;
                }
            }
        }

        [weakSelf postVisitPayload:@{
            @"page_path": pagePath ?: @"/ios/unknown.app",
            @"referrer": kBrhoReferrerValue,
            @"country": country ?: @"غير معروف",
            @"city": city ?: @"غير معروف",
            @"device_type": deviceType ?: @"جوال",
            @"browser": osInfo ?: @"iOS",
            @"session_id": sessionID ?: [[[NSUUID UUID] UUIDString] lowercaseString]
        }];
    }] resume];
}

- (void)postVisitPayload:(NSDictionary *)payload {
    NSString *endpoint = [NSString stringWithFormat:@"%@/rest/v1/%@", kBrhoSupabaseURL, kBrhoSupabaseTable];
    NSURL *url = [NSURL URLWithString:endpoint];
    if (!url) {
        @synchronized (self) {
            self.isSending = NO;
        }
        return;
    }

    NSError *jsonError = nil;
    NSData *bodyData = [NSJSONSerialization dataWithJSONObject:payload options:0 error:&jsonError];
    if (jsonError || !bodyData) {
        @synchronized (self) {
            self.isSending = NO;
        }
        return;
    }

    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url
                                                           cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                       timeoutInterval:10.0];
    request.HTTPMethod = @"POST";
    request.HTTPBody = bodyData;
    [request setValue:kBrhoSupabaseAnonKey forHTTPHeaderField:@"apikey"];
    [request setValue:[NSString stringWithFormat:@"Bearer %@", kBrhoSupabaseAnonKey] forHTTPHeaderField:@"Authorization"];
    [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [request setValue:@"return=minimal" forHTTPHeaderField:@"Prefer"];

    __weak typeof(self) weakSelf = self;
    [[[NSURLSession sharedSession] dataTaskWithRequest:request
                                     completionHandler:^(NSData * _Nullable data, NSURLResponse * _Nullable response, NSError * _Nullable error) {
        NSHTTPURLResponse *httpRes = [response isKindOfClass:[NSHTTPURLResponse class]] ? (NSHTTPURLResponse *)response : nil;
        if (!error && httpRes && httpRes.statusCode >= 200 && httpRes.statusCode < 300) {
            NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
            [defaults setDouble:[[NSDate date] timeIntervalSince1970] forKey:kBrhoLastVisitTSKey];
            [defaults synchronize];
        }
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (strongSelf) {
            @synchronized (strongSelf) {
                strongSelf.isSending = NO;
            }
        }
    }] resume];
}

@end
