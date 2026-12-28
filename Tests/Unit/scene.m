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

      IMFraming all = [scene framingForView: NSMakeSize(500, 500) close: NO whole: NO];
      PASS(all.scale == 0.5 && all.origin.x == 0 && all.origin.y == 50,
        "the whole desk fits, centered");

      IMFraming near = [scene framingForView: NSMakeSize(500, 500) close: YES whole: NO];
      NSRect screen = IMFramed(near, NSMakeRect(400, 50, 200, 270));
      PASS(near.scale > 3 * all.scale
           && NSContainsRect(NSMakeRect(-0.01, -0.01, 500.02, 500.02), screen),
        "leaning in fills the view with the screen and keeps all of it");
      PASS(fabs(near.scale * 270 - 500) < 0.01, "from top to bottom");

      /* A view of twice the Alto's screen and a half. */
      NSRect big = NSMakeRect(400, 50, 200, 270);
      NSSize tall = NSMakeSize(2000, 2000);
      IMFraming full = [scene framingForView: tall close: YES whole: NO];
      IMFraming twice = [scene framingForView: tall close: YES whole: YES];
      PASS(fabs(IMFramed(full, big).size.height - 2000) < 0.01, "as tall as the view");
      PASS(fabs(IMFramed(twice, big).size.height - 1616) < 0.01,
        "or only twice the Alto's points with whole multiples");

      NSRect half = IMFramed(IMFramingBetween(all, near, 0.5, big), big);
      NSRect start = IMFramed(all, big), end = IMFramed(near, big);
      PASS(fabs(half.size.width - sqrt(start.size.width * end.size.width)) < 0.01
           && fabs(NSMidX(half) - (NSMidX(start) + NSMidX(end)) / 2) < 0.01,
        "half way grows by the same factor and goes half the way");
      PASS(IMEase(0) == 0 && IMEase(0.5) == 0.5 && IMEase(1) == 1
           && IMEase(0.01) < 0.0001, "and starts and ends gently");

      PASS_EQUAL([scene partAt: NSMakePoint(110, 710)], @"key:a", "a key is found");
      PASS_EQUAL([scene partAt: NSMakePoint(139, 710)], @"key:s",
        "where two meet, the nearer one");
      PASS([scene partAt: NSMakePoint(500, 500)] == nil, "the desk is no key");
      PASS([IMPartDescription(@"key:a") hasPrefix: @"A key"]
           && [IMPartDescription(@"keyset:0") hasPrefix: @"Keyset key 1 of 5"]
           && [IMPartDescription(@"mouse:blue") hasPrefix: @"BLUE"]
           && [IMPartDescription(@"monitor") hasPrefix: @"Click"],
        "things on the desk say what they do");
    }
  return 0;
}
