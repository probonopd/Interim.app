/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <AppKit/AppKit.h>
#import "IMCatalogue.h"
#import "IMEmulation.h"

@interface IMMachineWindow : NSObject
- (instancetype) initWithEmulation: (IMEmulation *)emulation demo: (IMDemo *)demo;
- (void) show;
- (void) close;
- (IMEmulation *) emulation;
- (IMDemo *) demo;
- (NSWindow *) window;
/* Called when the window was closed. */
@property (copy) void (^closed)(void);

- (void) paste: (id)sender;
- (void) togglePause: (id)sender;
- (void) toggleClose: (id)sender;
- (BOOL) isClose;
- (void) togglePower: (id)sender;
- (void) typeCommand: (id)sender;      /* sender: representedObject */
- (void) pressAltoKey: (int)key;
- (void) clickButton: (int)button;
- (void) pressAbort: (id)sender;
- (void) saveScreenshot: (id)sender;
- (void) savePrintedPages: (id)sender;
- (void) setSpeed: (double)factor;
@end
