/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#ifndef IMEffects_hpp
#define IMEffects_hpp

#include <atomic>
#include <cmath>

/*
 * The noises of the desk, computed rather than recorded: a key, a mouse
 * button, a paddle of the keyset, the power switch and a seeking disk arm.
 * play() may be called from any thread, next() from the audio thread only.
 */
class IMEffects {
public:
  enum Kind { KEY, BUTTON, PADDLE, POWER, SEEK };
  static constexpr int COUNT = 5;

  explicit IMEffects(int rate) : _rate(rate), _asked(0), _noise(1)
  {
    for (int &age : _age)
      {
        age = -1;
      }
  }

  void play(Kind kind) { _asked.fetch_or(1u << kind); }

  float next()
  {
    const unsigned asked = _asked.load(std::memory_order_relaxed) != 0
      ? _asked.exchange(0) : 0;
    float sum = 0;

    for (int kind = 0; kind < COUNT; kind++)
      {
        /* Each noise is a filtered hiss over a low knock, dying away. */
        static constexpr float seconds[COUNT] = { 0.03f, 0.025f, 0.08f, 0.5f, 0.012f };
        static constexpr float pitch[COUNT] = { 1900, 2600, 420, 70, 900 };
        static constexpr float hiss[COUNT] = { 0.6f, 0.4f, 0.3f, 0.25f, 0.8f };
        static constexpr float volume[COUNT] = { 0.16f, 0.18f, 0.28f, 0.4f, 0.1f };

        if ((asked & (1u << kind)) != 0)
          {
            _age[kind] = 0;
          }
        if (_age[kind] < 0)
          {
            continue;
          }
        const float t = static_cast<float>(_age[kind]++) / _rate;

        if (t >= seconds[kind])
          {
            _age[kind] = -1;
            continue;
          }
        _noise = _noise * 1664525u + 1013904223u;
        const float white = static_cast<float>(_noise >> 16) / 32768.0f - 1.0f;
        const float tone = std::sin(6.2831853f * pitch[kind] * t);
        const float fade = 1.0f - t / seconds[kind];

        sum += volume[kind] * fade * fade
          * (hiss[kind] * white + (1.0f - hiss[kind]) * tone);
      }
    return sum;
  }

private:
  const int             _rate;
  std::atomic<unsigned> _asked;
  unsigned              _noise;
  int                   _age[COUNT];
};

#endif
