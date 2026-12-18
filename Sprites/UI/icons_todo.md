# Icons to generate in a PixelLab icon pass

Make these in the next 16x16 icon job, in the same style as the rest of
`icons16/` (Endesga 32, 1 px dark outline).

`passive` and `team_passive` are final hand-drawn icons (`tools/draw_icons.py`)
and are not regenerated.

| Name | Used for | Stand-in | Prompt idea |
|---|---|---|---|
| st_chain | Chain status | generated, reads as crossed lines | cyan lightning arc chaining between two small orbs |
| st_thorns | Thorns status | generated, reads as crossed lines | curled green thorny vine with sharp spikes |

## Frame kit v2: monster card pills (Chronicle, 2026-12-18)

Chronicle's card layout sketch: the element/class trait icons each sit in their
own pill, tinted in that trait's colour, stacked down the top-left corner, the evolution stars in a wide pill across the
top-right, the sprite in its own box in the middle, then a name bar, a
slimmer key-line bar and a small price bar stacked below. The pills keep the
icons and stars from clashing with the sprite and make them easy to read.
The build uses flat placeholder pills (MonsterCard, `_pill_style`) until the
kit provides them.

| Name | Size (1x) | Notes |
|---|---|---|
| card_pill_trait | 9-slice, one per trait icon (about 20 x 20), tinted per element/class colour | trait icons stacked top-left, one pill each |
| card_pill_h | 9-slice, holds three 16 px stars (about 54 x 20) | form stars, top-right |
| card_name_bar | 9-slice, card width | name |
| card_key_bar | 9-slice, slimmer than the name bar | key line |
| card_price_bar | 9-slice, small | price |
