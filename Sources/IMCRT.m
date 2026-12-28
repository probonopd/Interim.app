/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#include "IMCRT.h"

#include <string.h>

#include <stdlib.h>

/* How much of the afterglow is left after a thirtieth of a second.  The
   persistence of P40 is only known as "long", so this is by eye. */
enum { Decay = 150, Faint = 6, Side = 30, Gap = 196 };

/* The light of each level of the phosphor, lit by the beam and fading. */
static uint8_t fresh[256][3], fading[256][3];

static void colors(void)
{
  static const int black[3] = { 17, 20, 19 };
  static const int white[3] = { 226, 236, 238 };
  static const int after[3] = { 168, 206, 120 };

  for (int level = 0; level < 256; level++)
    {
      for (int c = 0; c < 3; c++)
        {
          fresh[level][c] = black[c] + (white[c] - black[c]) * level / 255;
          fading[level][c] = black[c] + (after[c] - black[c]) * level / 255;
        }
    }
}

bool IMCRTFrame(const uint8_t *lit, uint8_t *glow, uint8_t *out,
                int width, int height, bool lines)
{
  static uint16_t *across;
  static int acrossWidth;
  bool moving = false;

  if (fresh[255][0] == 0)
    {
      colors();
    }
  /* The corners are dimmer: 256 in the middle, a little less to the sides. */
  if (acrossWidth != width)
    {
      free(across);
      across = malloc(width * sizeof *across);
      acrossWidth = width;
      for (int x = 0; x < width; x++)
        {
          double d = 2.0 * x / width - 1;

          across[x] = 256 - 34 * d * d * d * d;
        }
    }
  for (int y = 0; y < height; y++)
    {
      const uint8_t *row = lit + (size_t)y * width * 4;
      uint8_t *kept = glow + (size_t)y * width;
      uint8_t *first = out + (size_t)y * (lines ? 2 : 1) * width * 4;
      uint8_t *second = lines ? first + width * 4 : NULL;
      double d = 2.0 * y / height - 1;
      int down = 256 - 34 * d * d * d * d;

      for (int x = 0; x < width; x++)
        {
          int now = row[x * 4];
          int left = x > 0 ? row[(x - 1) * 4] : now;
          int right = x < width - 1 ? row[(x + 1) * 4] : now;
          int after = kept[x] * Decay >> 8;
          const uint8_t *color;

          if (after < Faint)
            {
              after = 0;
            }
          /* The beam spreads a little to both sides. */
          int beam = now + ((left + right - 2 * now > 0 ? left + right - 2 * now : 0)
                            * Side >> 8);
          if (beam >= after)
            {
              color = fresh[beam > 255 ? 255 : beam];
              kept[x] = beam > 255 ? 255 : beam;
            }
          else
            {
              color = fading[after];
              kept[x] = after;
              moving = true;
            }
          int shade = across[x] * down >> 8;
          for (int c = 0; c < 3; c++)
            {
              int value = color[c] * shade >> 8;

              first[x * 4 + c] = value;
              if (second != NULL)
                {
                  second[x * 4 + c] = value * Gap >> 8;
                }
            }
          first[x * 4 + 3] = 255;
          if (second != NULL)
            {
              second[x * 4 + 3] = 255;
            }
        }
    }
  return moving;
}

bool IMChangedRows(const uint8_t *now, uint8_t *shown, int width, int height,
                   int *first, int *count)
{
  size_t row = (size_t)width * 4;
  int top = 0, bottom = height;

  while (top < height && memcmp(now + top * row, shown + top * row, row) == 0)
    {
      top++;
    }
  if (top == height)
    {
      return false;
    }
  while (memcmp(now + (bottom - 1) * row, shown + (bottom - 1) * row, row) == 0)
    {
      bottom--;
    }
  memcpy(shown + top * row, now + top * row, (size_t)(bottom - top) * row);
  *first = top;
  *count = bottom - top;
  return true;
}

bool IMShowsLife(const uint8_t *now, const uint8_t *before, int width, int height)
{
  int rows = 0, left = width, right = -1;

  for (int y = 0; y < height; y++)
    {
      size_t row = (size_t)y * width * 4;

      if (memcmp(now + row, before + row, (size_t)width * 4) == 0)
        {
          continue;
        }
      rows++;
      for (int x = 0; x < width; x++)
        {
          if (memcmp(now + row + x * 4, before + row + x * 4, 4) != 0)
            {
              left = x < left ? x : left;
              right = x > right ? x : right;
            }
        }
      if (rows >= 3 && right - left >= 2)
        {
          return true;
        }
    }
  return false;
}
