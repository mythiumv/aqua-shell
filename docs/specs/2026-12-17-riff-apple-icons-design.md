# Apple-style icons for Aqua Glass — design (short, approved 2026-12-17)

**Intent.** myth wants Riff's icons to look like Apple's (SF Symbols) to finish the Aqua Glass look.

**Constraint.** SF Symbols' license only allows use in apps for Apple platforms, so the real symbols are out. Riff's built-in "sf" pack covers ~12 icons and Riff forces its Solar pack at every start, so a theme can't switch icons.

**Approaches.** Framework7 Icons (MIT, iOS-style, picked by myth) vs hand-drawn SF-style SVGs.

**Design.**
- Icons from framework7-icons 5.0.5 (MIT, © Vladimir Kharlampidi), only the ~35 used paths copied into `extras/riff-aqua-glass.js` with the license notice.
- Plugin swaps each target button's `<svg>` content and attributes (viewBox 0 0 56 56, fill currentColor, no stroke), remembers the originals, restores them on stop (and so on Ctrl+Shift+R).
- A MutationObserver re-applies an icon if Riff redraws that button's svg.
- Stateful buttons carry outline + filled groups (`.aq-o`, `.aq-f`); the theme shows the filled one while the button has `.active` (like, shuffle, repeat, lyrics, queue, karaoke).
- Left to Riff: play/pause morph, volume morph, menu and settings-page icons.
- Map: player shuffle/backward_fill/forward_fill/repeat/heart/ellipsis/square_arrow_up/pencil/quote_bubble/list_bullet/slider_horizontal_3/dot_radiowaves_left_right/mic; Audio editor waveform; sidebar gear_alt/rectangle_stack_badge_plus/search/arrow_up_arrow_down/sidebar_left/sidebar_right/plus; rail nav music_albums/heart/folder/clock/gear_alt/list_bullet; top bar chevron_left/chevron_right, minus/square/xmark/rectangle_on_rectangle; panel close xmark.
