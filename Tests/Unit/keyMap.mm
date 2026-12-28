/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <Foundation/Foundation.h>
#import "Testing.h"
#include "../../Sources/IMKeyMap.mm"

int main(void)
{
  @autoreleasepool
    {
      PASS(IMKeyForCharacter('a').code == static_cast<int>(AltoKey::A),
        "letters are Alto letters");
      PASS(IMKeyForCharacter('A').code == static_cast<int>(AltoKey::A),
        "shifted letters are the same key");
      PASS(IMKeyForCharacter('!').code == static_cast<int>(AltoKey::DIGIT_1),
        "a shifted digit is the digit key");
      PASS(IMKeyForCharacter('"').code == static_cast<int>(AltoKey::QUOTE),
        "a double quote is the quote key");
      PASS(IMKeyForCharacter(NSF1FunctionKey).code == static_cast<int>(AltoKey::BLANK_TOP),
        "F1 is the top blank key");
      PASS(IMKeyForCharacter(NSF5FunctionKey).kind == IMKeyKeyset
           && IMKeyForCharacter(NSF5FunctionKey).code == 0, "F5 is keyset key 0");
      PASS(IMKeyForCharacter(NSF9FunctionKey).code == 4, "F9 is keyset key 4");
      PASS(IMKeyForCharacter(0x20ac).kind == IMKeyNone, "other characters are no key");
    }
  return 0;
}
