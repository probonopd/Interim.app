/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#include <stdbool.h>
#include <stdint.h>

/*
 * The look of the Alto's tube: an 875 line monitor standing upright,
 * interlaced at 60 fields a second, with the white, long persistence phosphor
 * P40, chosen against the flicker of the interlace.  So white is not quite
 * white, black is the dim glass, what goes dark fades through a yellow green,
 * the beam is soft and the corners are dimmer.
 *
 * "lit" and "out" are RGBA pictures of width by height, of which "lit" is
 * black and white.  "glow" is width by height bytes that the caller keeps
 * from one frame to the next, zero at first.  With "lines", "out" is twice as
 * high, with the darker gap between two scan lines.  Returns true while
 * something is still fading, so that another frame is due.
 */
bool IMCRTFrame(const uint8_t *lit, uint8_t *glow, uint8_t *out,
                int width, int height, bool lines);

/*
 * Whether the RGBA picture "now" differs from "shown", which is then brought
 * up to date.  "first" and "count" are the rows that hold all differences.
 * A screen on which nothing happens need not be drawn again.
 */
bool IMChangedRows(const uint8_t *now, uint8_t *shown, int width, int height,
                   int *first, int *count);

/* Whether the change between the RGBA pictures shows that a program is doing
   something: it reaches over three rows and three columns.  A blinking caret is
   narrower, and the flicker of the Alto's pointer is flatter. */
bool IMShowsLife(const uint8_t *now, const uint8_t *before, int width, int height);
