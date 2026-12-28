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
@end

/* Posted when a screen took the focus. */
extern NSString *const IMScreenFocused;
