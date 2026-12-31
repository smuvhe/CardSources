// CardSources.dylib entry point.
//
// Works in two modes:
// 1. LiveContainer nightly (UIAddOns): loaded by TweakLoader from
//    Documents/Tweaks/UIAddOns and registers with LCUITweakHelper.
// 2. LiveContainer 3.8.0 stable (host tweak): loaded by TweakLoader from
//    Documents/Tweaks when "LCLoadTweaksToSelf" is enabled. Since 3.8.0 has
//    no AddOn API, we swizzle UIKit's view-controller lifecycle and tab
//    selection hooks and let Swift overlay the Sources tab.

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "CardSources-Swift.h"

@interface NSUserDefaults (CardSourcesHostScheme)
+ (NSString *)lcAppUrlScheme;
+ (NSDictionary *)guestAppInfo;
@end

@protocol CardSourcesTweakHelper <NSObject>
+ (void)registerTabBarItem:(UIViewController * (^)(void))vcBuilder
                       tag:(NSString *)tag
               tabBarText:(NSString *)tabBarText
        tabBarSystemImage:(NSString *)tabBarSystemImage;
+ (void)registerURLHandlerForHost:(NSString *)host handler:(NSObject *)handler;
+ (void)registerSettingsPage:(UIViewController * (^)(void))builder;
@end

static void csScheduleRefresh(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        [CardSourcesOverlay refreshOverlay];
    });
}

// MARK: - LiveContainer 3.8.0 host hooks

static IMP csOrigViewDidAppear = NULL;
static IMP csOrigViewWillAppear = NULL;
static IMP csOrigViewDidLayout = NULL;
static IMP csOrigSetSelectedIndex = NULL;
static IMP csOrigSetSelectedVC = NULL;

static void csViewDidAppear(id self, SEL _cmd) {
    if (csOrigViewDidAppear) {
        ((void (*)(id, SEL))csOrigViewDidAppear)(self, _cmd);
    }
    csScheduleRefresh();
}

static void csViewWillAppear(id self, SEL _cmd) {
    if (csOrigViewWillAppear) {
        ((void (*)(id, SEL))csOrigViewWillAppear)(self, _cmd);
    }
    csScheduleRefresh();
}

static void csViewDidLayout(id self, SEL _cmd) {
    if (csOrigViewDidLayout) {
        ((void (*)(id, SEL))csOrigViewDidLayout)(self, _cmd);
    }
    csScheduleRefresh();
}

static void csSetSelectedIndex(id self, SEL _cmd, NSUInteger index) {
    if (csOrigSetSelectedIndex) {
        ((void (*)(id, SEL, NSUInteger))csOrigSetSelectedIndex)(self, _cmd, index);
    }
    csScheduleRefresh();
}

static void csSetSelectedVC(id self, SEL _cmd, UIViewController *controller) {
    if (csOrigSetSelectedVC) {
        ((void (*)(id, SEL, UIViewController *))csOrigSetSelectedVC)(self, _cmd, controller);
    }
    csScheduleRefresh();
}

static void csInstallHook(Class cls, SEL sel, IMP replacement, IMP *original) {
    if (!cls || !sel || !original) {
        return;
    }
    Method method = class_getInstanceMethod(cls, sel);
    if (!method) {
        return;
    }
    if (*original != NULL) {
        return; // already installed
    }
    *original = method_getImplementation(method);
    method_setImplementation(method, replacement);
}

static void csInstallLegacyHooks(void) {
    csInstallHook([UIViewController class], @selector(viewDidAppear:), (IMP)csViewDidAppear, &csOrigViewDidAppear);
    csInstallHook([UIViewController class], @selector(viewWillAppear:), (IMP)csViewWillAppear, &csOrigViewWillAppear);
    csInstallHook([UIViewController class], @selector(viewDidLayoutSubviews), (IMP)csViewDidLayout, &csOrigViewDidLayout);
    csInstallHook([UITabBarController class], @selector(setSelectedIndex:), (IMP)csSetSelectedIndex, &csOrigSetSelectedIndex);
    csInstallHook([UITabBarController class], @selector(setSelectedViewController:), (IMP)csSetSelectedVC, &csOrigSetSelectedVC);
    csScheduleRefresh();
}

// MARK: - Entry

// Tweaks in Documents/Tweaks are also injected into every guest app.
// In a guest process LiveContainer sets guestAppInfo before loading tweaks;
// in the host UI process guestAppInfo stays nil. Installing our hooks inside
// guest apps would overlay unrelated tab bars there, so bail out early.
static BOOL csIsHostProcess(void) {
    if ([NSUserDefaults respondsToSelector:@selector(guestAppInfo)]) {
        return [NSUserDefaults guestAppInfo] == nil;
    }
    // Fallback used by LCSourcesGrid: the host's Documents folder contains
    // the Applications directory, guest containers normally do not.
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    if (docs.length == 0) {
        return NO;
    }
    BOOL isDir = NO;
    NSString *appsDir = [docs stringByAppendingPathComponent:@"Applications"];
    return [[NSFileManager defaultManager] fileExistsAtPath:appsDir isDirectory:&isDir] && isDir;
}

__attribute__((constructor))
static void CardSourcesAddOnInit(void) {
    if (!csIsHostProcess()) {
        return;
    }
    NSString *scheme = nil;
    if ([NSUserDefaults respondsToSelector:@selector(lcAppUrlScheme)]) {
        scheme = [NSUserDefaults lcAppUrlScheme];
    }
    if (![scheme isEqualToString:@"livecontainer"]) {
        return;
    }

    Class helperClass = NSClassFromString(@"LCUITweakHelper");
    if (helperClass) {
        // Nightly AddOns mode. External add-ons are loaded before the built-in
        // LCSourceManagerAddOn and duplicate tab tags are ignored, so
        // registering "sources" here takes over the Sources tab.
        Class<CardSourcesTweakHelper> helper = (Class<CardSourcesTweakHelper>)helperClass;
        [helper registerTabBarItem:^{
            return [CardSourcesBridge makeRootViewController];
        } tag:@"sources"
           tabBarText:NSLocalizedString(@"lc.tabView.sources", nil)
           tabBarSystemImage:@"books.vertical"];

        [helper registerURLHandlerForHost:@"source" handler:[CardSourcesURLHandler shared]];

        [helper registerSettingsPage:^{
            return [CardSourcesBridge makeSettingsViewController];
        }];
        return;
    }

    // LiveContainer 3.8.0 stable: no AddOn API. Run as a host tweak loaded via
    // LCLoadTweaksToSelf and overlay the Sources tab.
    csInstallLegacyHooks();
}
