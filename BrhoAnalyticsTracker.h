#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface BrhoAnalyticsTracker : NSObject

+ (void)trackAppLaunchIfNeeded;

@end

NS_ASSUME_NONNULL_END
