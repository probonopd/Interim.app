/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <Foundation/Foundation.h>
#import "Testing.h"

#include "IMEffects.hpp"

#include <cmath>

/* The loudest sample of the next "count" samples. */
static float peak(IMEffects &effects, int count)
{
  float loudest = 0;

  for (int i = 0; i < count; i++)
    {
      float level = effects.next();

      loudest = std::fmax(loudest, std::fabs(level));
    }
  return loudest;
}

int main(void)
{
  @autoreleasepool
    {
      IMEffects effects(48000);

      PASS(peak(effects, 1000) == 0, "it is silent until something is played");
      for (int kind = 0; kind < IMEffects::COUNT; kind++)
        {
          effects.play(static_cast<IMEffects::Kind>(kind));
          float loudest = peak(effects, 4800);

          PASS(loudest > 0.02f && loudest <= 1.0f, "each effect is heard");
          peak(effects, 48000);
          PASS(peak(effects, 1000) == 0, "each effect ends within a second");
        }
    }
  return 0;
}
