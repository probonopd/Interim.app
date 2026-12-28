/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <Foundation/Foundation.h>
#import "Testing.h"

#include "IMCRT.h"

enum { W = 16, H = 8 };

int main(void)
{
  @autoreleasepool
    {
      uint8_t lit[W * H * 4], glow[W * H] = { 0 }, out[W * H * 8];
      int middle = (H / 2 * W + W / 2) * 4;

      memset(lit, 255, sizeof lit);
      PASS(!IMCRTFrame(lit, glow, out, W, H, false), "a still picture is done at once");
      PASS(out[middle] > 200 && out[middle] < 255, "white is not quite white");
      PASS(out[0] < out[middle], "the corners are dimmer");

      memset(lit, 0, sizeof lit);
      PASS(IMCRTFrame(lit, glow, out, W, H, false), "what goes dark still glows");
      PASS(out[middle + 1] > out[middle + 2] + 30, "yellow green");
      int frames = 1;
      while (IMCRTFrame(lit, glow, out, W, H, false) && frames < 60)
        {
          frames++;
        }
      PASS(frames > 3 && frames < 15, "for a fraction of a second");
      PASS(out[middle] > 0 && out[middle] < 40, "black is the dim glass");

      memset(lit, 255, sizeof lit);
      IMCRTFrame(lit, glow, out, W, H, true);
      int line = H / 2 * 2 * W * 4 + W / 2 * 4;
      PASS(out[line + W * 4] < out[line] * 9 / 10, "scan lines have a darker gap");

      /* Only what changed is drawn again. */
      uint8_t now[W * H * 4] = { 0 }, shown[W * H * 4] = { 0 };
      int first = -1, count = -1;
      PASS(!IMChangedRows(now, shown, W, H, &first, &count), "nothing changed");
      now[2 * W * 4] = 1;
      now[5 * W * 4 + 7] = 1;
      PASS(IMChangedRows(now, shown, W, H, &first, &count) && first == 2 && count == 4,
        "the rows from the first to the last changed one");
      PASS(!IMChangedRows(now, shown, W, H, &first, &count), "and they are remembered");

      /* What an idle Alto does is no sign of life. */
      uint8_t then[W * H * 4] = { 0 }, idle[W * H * 4] = { 0 };
      PASS(!IMShowsLife(idle, then, W, H), "nor is no change at all");
      for (int y = 1; y < H; y++)
        {
          idle[(y * W + 5) * 4] = idle[(y * W + 6) * 4] = 255;
        }
      PASS(!IMShowsLife(idle, then, W, H), "a blinking caret");
      memset(idle, 0, sizeof idle);
      memset(idle + 2 * W * 4, 255, W * 4);
      memset(idle + 6 * W * 4, 255, W * 4);
      PASS(!IMShowsLife(idle, then, W, H), "a flickering row or two");
      memset(idle + 7 * W * 4, 255, W * 4);
      PASS(IMShowsLife(idle, then, W, H), "more than that, such as a digit, is");
    }
  return 0;
}
