/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <AppKit/AppKit.h>
#import "Sources/IMAppController.h"

int main(int argc, const char **argv)
{
  @autoreleasepool
    {
      NSApplication *application = [NSApplication sharedApplication];
      IMAppController *controller = [[IMAppController alloc] init];

      [application setDelegate: controller];
      [application run];
    }
  return 0;
}
