/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <Foundation/Foundation.h>
#import "Testing.h"

static BOOL fetch(NSString *root)
{
  NSTask *task = [[NSTask alloc] init];

  [task setLaunchPath: @"/bin/bash"];
  [task setArguments: @[ @"../../fetch-some.sh",
    [root stringByAppendingPathComponent: @"resources"],
    [root stringByAppendingPathComponent: @"Sources.txt"],
    @"contralto2/ROM", @"disks/p.dsk" ]];
  [task launch];
  [task waitUntilExit];
  return [task terminationStatus] == 0;
}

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
      NSFileManager *files = [NSFileManager defaultManager];
      NSString *pack = [root stringByAppendingPathComponent:
                             @"resources/restricted/disks/p.dsk"];
      NSString *rom = [root stringByAppendingPathComponent:
                            @"resources/restricted/contralto2/ROM/u1"];

      put([root stringByAppendingPathComponent: @"site/rom"], @"abc");
      put([root stringByAppendingPathComponent: @"site/pack"], @"abc");
      put([root stringByAppendingPathComponent: @"Sources.txt"],
        [NSString stringWithFormat:
          @"contralto2/ROM/u1\tfile://%@/site/rom\ndisks/p.dsk\tfile://%@/site/pack\n",
          root, root]);
      /* The sha256 of "abc", and a wrong one. */
      NSString *good =
        @"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad";
      NSString *manifest = [root stringByAppendingPathComponent:
                                   @"resources/MANIFEST.sha256"];

      put(manifest, [NSString stringWithFormat:
        @"%@  restricted/contralto2/ROM/u1\n%064d  restricted/disks/p.dsk\n", good, 0]);
      PASS(!fetch(root), "a file with another checksum fails");
      PASS(![files fileExistsAtPath: pack] && ![files fileExistsAtPath: rom],
        "and nothing is installed");
      put(manifest, [NSString stringWithFormat:
        @"%@  restricted/contralto2/ROM/u1\n%@  restricted/disks/p.dsk\n", good, good]);
      PASS(fetch(root), "files with the pinned checksums are fetched");
      PASS([files fileExistsAtPath: pack] && [files fileExistsAtPath: rom],
        "and installed where upstream puts them");
      [files removeItemAtPath: root error: NULL];
    }
  return 0;
}
