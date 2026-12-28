/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <Foundation/Foundation.h>

/* The PROMs and packs, which belong to Xerox, are never shipped with the
   app.  Upstream's own scripts download and verify them into a copy of its
   tools that is kept in the user's Library. */
@interface IMResources : NSObject
/* "bundled" is the copy of upstream in the app, "support" the folder of the
   app in the user's Library. */
- (instancetype) initWithBundled: (NSString *)bundled support: (NSString *)support;
/* Copies upstream's tools to the Library if the app's version changed.  What
   was downloaded before stays. */
- (BOOL) prepare: (NSError **)error;
- (NSString *) folder;       /* the copy in the Library */
- (NSString *) resources;    /* folder/resources */
- (NSString *) restricted;   /* folder/resources/restricted */
- (NSString *) logFile;
/* Files missing for the packs named, the PROMs included. */
- (NSArray *) missingForPacks: (NSArray *)packs;
/* Whether some site has each of these as it is (Sources.txt), so that
   fetch-some.sh can get only them, a few MB. */
- (BOOL) canFetchAlone: (NSArray *)names;
/* The disks that upstream's build recipes read and its download makes. */
- (NSArray *) recipeInputs;
/* Removes what a full download leaves behind and no demo reads: copies of
   whole archives, about 1.5 GB.  "packs" are those of all demos.  The PROMs
   and the disks that upstream's build recipes read stay too. */
- (void) trimKeeping: (NSArray *)packs;
/* The scripts that make the packs that no site has, in the order to run. */
+ (NSArray *) buildScriptsForPacks: (NSArray *)packs;
/* Commands the scripts need that are not on this computer. */
+ (NSArray *) missingCommandsForBuilding: (BOOL)building;
/* Removes all that was downloaded and built. */
- (BOOL) removeDownloads: (NSError **)error;
- (unsigned long long) downloadedBytes;
@end

/* Runs one of upstream's scripts in the folder of an IMResources, in a
   process group of its own so that it can be cancelled with all it starts. */
@interface IMScript : NSObject
- (instancetype) initWithResources: (IMResources *)resources name: (NSString *)name;
- (instancetype) initWithResources: (IMResources *)resources name: (NSString *)name
                         arguments: (NSArray *)arguments;
/* Calls come on the main thread.  error is nil on success. */
- (BOOL) start: (void (^)(NSString *line))output
          done: (void (^)(NSString *error))done;
- (void) cancel;
@end
