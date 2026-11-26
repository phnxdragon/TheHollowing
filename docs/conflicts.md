# Constraint conflicts (mirror of everything filed to SL, JP copied)

None filed yet. Candidates noted during M0-04/05/06 setup (to be filed by Code Lead after review):

1. **Pass 11 §2/§6 side-bar touch controls vs root `stretch/mode=viewport`.** With viewport
   stretch the whole window renders at 256×224, so side-bar buttons can't be drawn at native
   resolution outside the game image. M0 uses viewport stretch for the exit check; M0 task 3
   (input/touch) likely moves to a 256×224 SubViewport scaled by a custom integer scaler,
   with native-res UI in the bars. Implementation change, not a spec change.
2. **Pass 11 §2 safe-area integer scale.** Godot's built-in integer scale uses the full
   window, not the iOS safe area. Needs the same custom scaler using
   `DisplayServer.get_display_safe_area()`.
3. **Pass 11 §2 optional 8:7 "CRT aspect" mode** is a non-integer horizontal stretch; also
   requires the custom scaler. Not a conflict with the rule (it's an opt-in mode), noted.
4. **Pass 11 §2 vsync on + input lag ≤ 1 frame** — vsync adds latency; needs measurement on
   device. Possible mitigation: process input at the start of the logic tick.
5. **Pass 11 §2 30 fps battery saver** — render at 30 with logic still 60 Hz (2 ticks/frame)
   is supported by the fixed step; needs SL confirmation that logic stays 60 Hz.
