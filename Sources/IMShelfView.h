/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <AppKit/AppKit.h>
#import "IMCatalogue.h"

/* The demos as disk cartridges standing on wooden shelves. */
@interface IMShelfView : NSView
@property (nonatomic, copy) NSArray *demos;
@property (nonatomic, readonly) IMDemo *selectedDemo;
@property (copy) void (^selectionChanged)(void);
@property (copy) void (^opened)(void);
- (void) select: (IMDemo *)demo;
/* Sizes itself to its scroll view and number of demos. */
- (void) arrange;
- (NSUInteger) columns;
- (NSRect) frameOfItem: (NSUInteger)item;
/* NSNotFound between the cartridges. */
- (NSUInteger) itemAtPoint: (NSPoint)point;
@end
