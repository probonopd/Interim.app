---
name: skeuomorphic-hardware-ui
description: Make a photorealistic, working picture of real hardware as an app's interface (desk, monitor, keyboard, drive, mouse with live screen and pressable parts). Use when asked for a skeuomorphic or photo-like interface of a device.
---

# Skeuomorphic hardware interfaces

How `Art/` and `Sources/IMScene*` of this project were made: the Xerox Alto as a
picture one can use.

## Photos are reference, renders are shipped

1. Collect photos of the real machine from several sides. Look at them for
   proportions, colors, materials, labels, wear and how light falls.
2. Do not ship them: they belong to their photographers. Model the machine
   yourself and render it. Say in the README that no photo is part of the app.
   Use a photo itself only if the user owns it or its license allows it, and
   then credit it.
3. If a site rate limits or refuses, use another source.

A drawing with gradients reads as "skeuomorphic", not as "photo". For a photo
look use a path tracer: `tools/render-art.py` uses Blender as a Python module
(`pip install bpy` in a venv).

## The model

- One script builds the whole scene in real units, so the picture can always be
  made again. Commit the script with the pictures.
- What sells it: beveled edges on everything, slight roughness variation, bump
  grain on plastic, yellowing as slow color noise, wood grain, a large soft key
  light with a dim cool fill, denoising, a filmic view transform.
- Camera level with a lens shift, so that verticals stay vertical and the
  screen stays a true rectangle that live pixels can fill.
- Name every pressable part when you model it.

## Pictures and layout

Render with one camera and only one thing changed:

| Picture | Change | Used for |
| --- | --- | --- |
| `desk.jpg` | none | at rest |
| `desk-down.jpg` | every key and button pressed | copy the patch of a held part |
| `desk-lit.jpg` | every lamp lit | copy the patch of a lit lamp |

Write `layout.json` from the same script: project the 3D corners to pixels for
the screen, each part's click rectangle and the patch that changes when it
moves. The app never holds a hand-measured coordinate. Call
`view_layer.update()` after moving the camera, or the numbers are stale.

A patch that overlaps a neighbor moves the neighbor too: draw it a few pixels
inset.

## In the app

- Draw the picture, then the patches, then the live screen as a subview.
- Framing is a scale and an origin. Keep the math free of views so it can be
  tested (`IMScene`, `Tests/Unit/scene.m`).
- Zooming: change the scale by a constant factor per step and move the screen's
  center in a straight line, ease in and out, run at 60 Hz, use a fast
  interpolation while moving and the fine one at rest.
- Integer pixel multiples: compute the screen rectangle exactly; rounding by
  one pixel drops to the next lower multiple.
- Everything that can be clicked gets a tooltip. A right click holds a key, for
  chords with one pointer.
- Color or label what users must tell apart, even if the original did not.
- Only the machine is skeuomorphic. Choosers, preferences and dialogs stay in
  the system theme.

## Check it

- Render drafts at low samples first; `--layout` writes only the numbers.
- Screenshot the running app at rest, pressed, lit and zoomed, and look at each
  next to a reference photo. Fix what gives it away first.
