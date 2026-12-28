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
      put([[r folder] stringByAppendingPathComponent: @"Sources.txt"],
        @"contralto2/ROM/u1\thttp://x/u1\ndisks/p.dsk\thttp://x/p\n");
      PASS([r canFetchAlone: (@[ @"contralto2/ROM", @"disks/p.dsk" ])],
        "files some site has as they are can be fetched alone");
      PASS(![r canFetchAlone: (@[ @"disks/p.dsk", @"disks/q.dsk" ])],
        "not those upstream has to put together");

      NSString *kept = [[r restricted] stringByAppendingPathComponent: @"disks/k.dsk"];
      NSString *rom = [[r restricted] stringByAppendingPathComponent: @"contralto2/ROM/u1"];
      NSString *extra = [[r restricted] stringByAppendingPathComponent: @"chm/big"];
      NSString *cache = [[r resources] stringByAppendingPathComponent: @".cache/repo/f"];
      put(kept, @"k");
      put(rom, @"rom");
      put(extra, @"extra");
      put(cache, @"cache");
      put([[r resources] stringByAppendingPathComponent: @".cache/alto_files/f"], @"f");
      put([[r folder] stringByAppendingPathComponent: @"tools/z-pack/compile.room.json"],
        @"{\"drive0\": \"disks/s.dsk\", \"drive1\": \"disks/s-in-progress.dsk\"}");
      put([[r resources] stringByAppendingPathComponent: @"MANIFEST.sha256"],
        @"00  restricted/disks/s.dsk\n");
      NSString *source = [[r restricted] stringByAppendingPathComponent: @"disks/s.dsk"];
      put(source, @"s");
      PASS_EQUAL([r recipeInputs], (@[ @"disks/s.dsk" ]),
        "the disks a build reads are known");
      [r trimKeeping: (@[ @"disks/k.dsk" ])];
      NSFileManager *files = [NSFileManager defaultManager];
      PASS([files fileExistsAtPath: kept] && [files fileExistsAtPath: rom]
           && [files fileExistsAtPath: source],
        "trimming keeps the PROMs, the disks of demos and build sources");
      PASS(![files fileExistsAtPath: extra] && ![files fileExistsAtPath: pack]
           && ![files fileExistsAtPath: cache],
        "and drops the rest");
      put(pack, @"pack");

      PASS([r removeDownloads: &error]
           && ![[NSFileManager defaultManager] fileExistsAtPath: pack],
        "downloads can be removed");
      [[NSFileManager defaultManager] removeItemAtPath: root error: NULL];
    }
  return 0;
}
