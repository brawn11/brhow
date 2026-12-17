#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface BrhoVisitTracker : NSObject

@property (nonatomic, copy, readonly) NSString *brandName;
@property (nonatomic, copy, readonly) NSString *telegramChannelURLString;
@property (nonatomic, copy, readonly) NSString *telegramDeepLinkURLString;
@property (nonatomic, copy, readonly) NSString *supabaseURLString;
@property (nonatomic, copy, readonly) NSString *supabaseAnonKey;

+ (instancetype)sharedTracker;

- (void)recordVisitIfNeeded;
- (void)openTelegramChannel;

@end

NS_ASSUME_NONNULL_END
