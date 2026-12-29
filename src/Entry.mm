#import "OverlayMenu.hpp"
#import <UIKit/UIKit.h>

namespace {
id g_DidBecomeActiveObserver = nil;
}

__attribute__((constructor))
static void FreeFireMenuInit() {
    @autoreleasepool {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive) {
                ff::OverlayMenu::Instance().Start();
            }
        });

        g_DidBecomeActiveObserver = [NSNotificationCenter.defaultCenter
            addObserverForName:UIApplicationDidBecomeActiveNotification
                        object:nil
                         queue:NSOperationQueue.mainQueue
                    usingBlock:^(NSNotification* note) {
                        (void)note;
                        ff::OverlayMenu::Instance().Start();
                    }];
    }
}

__attribute__((destructor))
static void FreeFireMenuShutdown() {
    @autoreleasepool {
        if (g_DidBecomeActiveObserver) {
            [NSNotificationCenter.defaultCenter removeObserver:g_DidBecomeActiveObserver];
            g_DidBecomeActiveObserver = nil;
        }
        ff::OverlayMenu::Instance().Stop();
    }
}
