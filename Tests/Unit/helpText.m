/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <AppKit/AppKit.h>
#import "Testing.h"
#include "../../Sources/IMHelpText.m"

static NSString *render(NSString *html)
{
  return [IMHelpText(html) string];
}

int main(void)
{
  @autoreleasepool
    {
      START_SET("help text")

      /* Fonts need the application and its display. */
      if (getenv("DISPLAY") == NULL)
        {
          SKIP("no display")
        }
      [NSApplication sharedApplication];
      PASS_EQUAL(render(@"<p>One   <b>two</b>\n three</p><p>four</p>"),
        @"One two three\nfour\n", "white space collapses, paragraphs break");
      PASS_EQUAL(render(@"<head><title>x</title></head><p>y</p>"), @"y\n",
        "the head is hidden");
      PASS_EQUAL(render(@"<p class=\"onlyWeb\">web</p><p class=\"onlyIOS\">ios</p>ok"),
        @"ok", "parts for the web and iOS apps are left out");
      PASS_EQUAL(render(@"<ol><li><h3>Start</h3></li><li><p>Go</p></li></ol>"),
        @"1.\tStart\n2.\tGo\n", "numbered steps keep their number on the line");
      PASS_EQUAL(render(@"a &lt;b&gt; &amp; &#65; &mdash;"),
        @"a <b> & A \u2014", "entities are decoded");
      PASS_EQUAL(render(@"<svg viewBox=\"0 0 1 1\"><rect x=\"1\"/></svg>z"), @"z",
        "drawings are left out");
      PASS_EQUAL(render(@"middle, or Option+click (Alt+click)"),
        @"middle, or Alt+click", "keys are named as this app has them");
      PASS_RUNS(render(@"<p>broken <b"), "broken input does not crash");

      END_SET("help text")
    }
  return 0;
}
