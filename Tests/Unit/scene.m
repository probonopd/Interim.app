/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <Foundation/Foundation.h>
#import "Testing.h"

#import "IMScene.h"

int main(void)
{
  @autoreleasepool
    {
      NSDictionary *layout = @{
        @"size": @[ @1000, @800 ],
        @"monitor": @[ @350, @0, @300, @400 ],
        @"screen": @[ @400, @50, @200, @270 ],
        @"parts": @{
          @"key:a": @{ @"hit": @[ @100, @700, @40, @30 ], @"patch": @[ @98, @698, @44, @36 ] },
          @"key:s": @{ @"hit": @[ @130, @700, @40, @30 ], @"patch": @[ @128, @698, @44, @36 ] } } };
      IMScene *scene = [[IMScene alloc] initWithLayout: layout];

      IMFraming all = [scene framingForView: NSMakeSize(500, 500) close: NO];
      PASS(all.scale == 0.5 && all.origin.x == 0 && all.origin.y == 50,
        "the whole desk fits, centered");

      IMFraming near = [scene framingForView: NSMakeSize(500, 500) close: YES];
      NSRect screen = IMFramed(near, NSMakeRect(400, 50, 200, 270));
      PASS(near.scale > 3 * all.scale
           && NSContainsRect(NSMakeRect(0, 0, 500, 500), screen),
        "leaning in fills the view with the screen and keeps all of it");
      PASS(near.origin.x <= 0 && near.origin.x + near.scale * 1000 >= 500,
        "and shows no edge of the picture at the sides");

      PASS_EQUAL([scene partAt: NSMakePoint(110, 710)], @"key:a", "a key is found");
      PASS_EQUAL([scene partAt: NSMakePoint(139, 710)], @"key:s",
        "where two meet, the nearer one");
      PASS([scene partAt: NSMakePoint(500, 500)] == nil, "the desk is no key");
    }
  return 0;
}
