/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <Foundation/Foundation.h>
#import "Testing.h"
#import "IMResources.h"

static void put(NSString *path, NSString *text)
{
  [[NSFileManager defaultManager]
    createDirectoryAtPath: [path stringByDeletingLastPathComponent]
    withIntermediateDirectories: YES attributes: nil error: NULL];
  [text writeToFile: path atomically: NO encoding: NSUTF8StringEncoding error: NULL];
}

int main(void)
{
  @autoreleasepool
    {
      NSString *root = [NSTemporaryDirectory() stringByAppendingPathComponent:
        [[NSProcessInfo processInfo] globallyUniqueString]];
      NSString *bundled = [root stringByAppendingPathComponent: @"bundled"];
      IMResources *r = [[IMResources alloc] initWithBundled: bundled
        support: [root stringByAppendingPathComponent: @"support"]];
      NSError *error = nil;

      put([bundled stringByAppendingPathComponent: @"VERSION"], @"1");
      put([bundled stringByAppendingPathComponent: @"tools/a"], @"a");
      put([bundled stringByAppendingPathComponent: @"resources/runs/x.json"], @"{}");
      PASS([r prepare: &error], "upstream is copied to the Library");

      NSString *pack = [[r restricted] stringByAppendingPathComponent: @"disks/p.dsk"];
      put(pack, @"pack");
      put([bundled stringByAppendingPathComponent: @"VERSION"], @"2");
      put([bundled stringByAppendingPathComponent: @"tools/a"], @"b");
      PASS([r prepare: &error], "a new version is copied");
      PASS_EQUAL(([NSString stringWithContentsOfFile:
        [[r folder] stringByAppendingPathComponent: @"tools/a"]]), @"b",
        "the tools are the new ones");
      PASS([[NSFileManager defaultManager] fileExistsAtPath: pack],
        "what was downloaded stays");

      PASS_EQUAL([r missingForPacks: (@[ @"disks/p.dsk", @"disks/q.dsk" ])],
        (@[ @"contralto2/ROM", @"disks/q.dsk" ]), "missing PROMs and packs are named");
      PASS_EQUAL(([IMResources buildScriptsForPacks:
        @[ @"disks/diablo/tex.dsk44", @"disks/diablo/good/games.dsk",
           @"disks/trident/ivy.dsk300" ]]),
        (@[ @"build-tex-pack.sh", @"build-ivy-pack.sh" ]),
        "only packs that no site has are built");
      PASS([r removeDownloads: &error]
           && ![[NSFileManager defaultManager] fileExistsAtPath: pack],
        "downloads can be removed");
      [[NSFileManager defaultManager] removeItemAtPath: root error: NULL];
    }
  return 0;
}
