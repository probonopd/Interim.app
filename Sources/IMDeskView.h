/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <AppKit/AppKit.h>
#import "IMEmulation.h"

@class IMMachineWindow;

/*
 * The things on the desk beside the screen: two disk drives, the three button
 * mouse, the five key keyset, the Alto's unlabeled keys and a few switches.
 */
@interface IMDeskView : NSView
- (instancetype) initWithEmulation: (IMEmulation *)emulation
                             owner: (IMMachineWindow *)owner;
@property (copy) NSString *status;
/* Reads the drives and held keys, and redraws if they changed. */
- (void) refresh;
@end

enum { IMDeskWidth = 236, IMDeskHeight = 596, IMDeskMargin = 12 };
