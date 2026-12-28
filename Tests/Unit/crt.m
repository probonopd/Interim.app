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
    }
  return 0;
}
