// CardSources.dylib entry point.
// Calls into LiveContainer's LCUITweakHelper at runtime (no link dependency on the host).

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "CardSources-Swift.h"

@interface NSUserDefaults (CardSourcesHostScheme)
+ (NSString *)lcAppUrlScheme;
@end

@protocol CardSourcesTweakHelper <NSObject>
+ (void)registerTabBarItem:(UIViewController * (^)(void))vcBuilder
                       tag:(NSString *)tag
               tabBarText:(NSString *)tabBarText
        tabBarSystemImage:(NSString *)tabBarSystemImage;
+ (void)registerURLHandlerForHost:(NSString *)host handler:(NSObject *)handler;
+ (void)registerSettingsPage:(UIViewController * (^)(void))builder;
@end

__attribute__((constructor))
static void CardSourcesAddOnInit(void) {
    Class<CardSourcesTweakHelper> helper =
        (Class<CardSourcesTweakHelper>)NSClassFromString(@"LCUITweakHelper");
    if (!helper) {
        return;
    }

    // Only register inside the main LiveContainer host process.
    NSString *scheme = nil;
    if ([NSUserDefaults respondsToSelector:@selector(lcAppUrlScheme)]) {
        scheme = [NSUserDefaults lcAppUrlScheme];
    }
    if (![scheme isEqualToString:@"livecontainer"]) {
        return;
    }

    // External add-ons are loaded before the built-in LCSourceManagerAddOn, and
    // LCUITweakHelper ignores duplicate tab tags - so registering "sources"
    // here takes over the Sources tab.
    [helper registerTabBarItem:^{
        return [CardSourcesBridge makeRootViewController];
    } tag:@"sources"
       tabBarText:NSLocalizedString(@"lc.tabView.sources", nil)
       tabBarSystemImage:@"books.vertical"];

    [helper registerURLHandlerForHost:@"source" handler:[CardSourcesURLHandler shared]];

    [helper registerSettingsPage:^{
        return [CardSourcesBridge makeSettingsViewController];
    }];
}
