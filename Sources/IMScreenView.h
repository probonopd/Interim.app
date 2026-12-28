/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <AppKit/AppKit.h>
#import "IMEmulation.h"

/* The screen of one Alto, which also takes its keyboard and mouse. */
@interface IMScreenView : NSView
- (instancetype) initWithEmulation: (IMEmulation *)emulation
                           machine: (NSUInteger)machine;
@property (readonly) NSUInteger machine;
/* Redraws if the Alto's screen changed. */
- (void) refresh;
- (NSBitmapImageRep *) screenImage;
/* While the view moves, where to draw the Alto's screen, and quickly; empty
   when at rest. */
@property (nonatomic) NSRect moving;
/* Where the Alto's screen is in the view when at rest. */
- (NSRect) screenRect;
@end

/* Posted when a screen took the focus. */
extern NSString *const IMScreenFocused;
