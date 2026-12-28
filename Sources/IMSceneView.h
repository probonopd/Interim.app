/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <AppKit/AppKit.h>
#import "IMEmulation.h"

@class IMMachineWindow;

/*
 * The Alto on its desk: the rendered picture with the live screen in it, and
 * the keyboard, keyset, mouse and drive as things to press.  A room of
 * several Altos stands their monitors side by side on the same desk.
 */
@interface IMSceneView : NSView
/* "screens" are the IMScreenViews, which become subviews. */
- (instancetype) initWithEmulation: (IMEmulation *)emulation
                             owner: (IMMachineWindow *)owner
                           screens: (NSArray *)screens
                             names: (NSArray *)names;
/* The size of content that shows the desk without borders. */
- (NSSize) naturalSize;
@property (copy) NSString *status;
/* Only the monitors: the preference hides the desk. */
@property (nonatomic) BOOL withoutDesk;
/* Leaning in towards the screen. */
@property (nonatomic, readonly, getter=isClose) BOOL close;
- (void) toggleClose;
/* NO if already close. */
- (BOOL) leanIn;
/* Reads the drives and held keys, and redraws what changed. */
- (void) refresh;
@end
