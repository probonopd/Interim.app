/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <AppKit/AppKit.h>
#import "IMCatalogue.h"

@interface IMLauncher : NSObject
- (instancetype) initWithCatalogue: (IMCatalogue *)catalogue;
- (void) show: (id)sender;
/* Called with the chosen demo. */
@property (copy) void (^start)(IMDemo *demo);
- (IMDemo *) selectedDemo;
- (void) select: (IMDemo *)demo;
@end
