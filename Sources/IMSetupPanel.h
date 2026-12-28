/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <AppKit/AppKit.h>
#import "IMResources.h"

/* Gets what a demo needs: runs upstream's scripts one after the other, with
   progress, cancel and a way to try again. */
@interface IMSetupPanel : NSObject
- (instancetype) initWithResources: (IMResources *)resources;
/* "packs" are those the demo needs; "ready" is called once they are there. */
- (void) getPacks: (NSArray *)packs named: (NSString *)demo
            ready: (void (^)(void))ready;
- (BOOL) busy;
- (void) cancel;
@end
