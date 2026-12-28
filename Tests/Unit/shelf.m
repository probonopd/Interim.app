/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <AppKit/AppKit.h>
#import "Testing.h"

#import "IMShelfView.h"

int main(void)
{
  @autoreleasepool
    {
      START_SET("shelf")
      if (getenv("DISPLAY") == NULL)
        {
          SKIP("views need a display")
        }
      [NSApplication sharedApplication];
      NSScrollView *scroll = [[NSScrollView alloc]
        initWithFrame: NSMakeRect(0, 0, 376, 400)];
      IMShelfView *shelf = [[IMShelfView alloc]
        initWithFrame: [[scroll contentView] bounds]];
      NSMutableArray *demos = [NSMutableArray array];

      [scroll setDocumentView: shelf];
      for (int i = 0; i < 10; i++)
        {
          [demos addObject: [NSString stringWithFormat: @"%d", i]];
        }
      [shelf setDemos: (id)demos];
      PASS([shelf columns] == 3, "three cartridges stand side by side");
      PASS([shelf bounds].size.height >= [shelf frameOfItem: 9].origin.y
           + [shelf frameOfItem: 9].size.height, "all of them can be scrolled to");
      NSRect fifth = [shelf frameOfItem: 4];
      PASS([shelf itemAtPoint: NSMakePoint(NSMidX(fifth), NSMidY(fifth))] == 4,
        "a click finds the cartridge under it");
      PASS([shelf itemAtPoint: NSMakePoint(1, 1)] == NSNotFound,
        "a click beside them finds none");
      [shelf select: [demos objectAtIndex: 7]];
      PASS_EQUAL((id)[shelf selectedDemo], @"7", "a demo can be selected");
      END_SET("shelf")
    }
  return 0;
}
