/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <Foundation/Foundation.h>

/* One demo: a run of one Alto, or a room of several. */
@interface IMDemo : NSObject
/* Such as "runs/pinball.json", below the resources folder. */
@property (copy) NSString *identifier;
@property (copy) NSString *name;
@property (copy) NSString *summary;
@property (copy) NSArray *topics;
@property BOOL featured;
@property BOOL room;
/* Paths below resources/restricted of the packs the demo needs. */
@property (copy) NSArray *packs;
@property (copy) NSString *screenshot;
@end

/* The runs and rooms that upstream offers, read from its resources folder. */
@interface IMCatalogue : NSObject
- (instancetype) initWithResources: (NSString *)resources;
- (NSArray *) demos;
- (IMDemo *) demoWithIdentifier: (NSString *)identifier;
/* HTML of the demo's steps, or nil. */
- (NSString *) helpHTMLForDemo: (IMDemo *)demo;
/* The general help on keys and mouse. */
- (NSString *) usingInterimHTML;
/* Files that could not be read, one line each. */
- (NSArray *) problems;
@end
