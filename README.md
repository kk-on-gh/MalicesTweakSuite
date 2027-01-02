# Malice's Tweak Suite for EllesmereUI

I did this stuff mostly for myself, and then for a handful of friends, so maybe it'll suit some others too.

Small quality-of-life tweaks for [EllesmereUI](https://www.curseforge.com/wow/addons/ellesmereui), all in one **Malice's Tweak Suite** section of the EllesmereUI options panel. Type `/mts` to open it.

Every module starts switched off and does no work until you turn something on.

## Installation

Install via CurseForge, Wago, or a CurseForge-compatible addon manager. Or download the zip from [Releases](https://github.com/kk-on-gh/MalicesTweakSuite/releases) and extract it into your `Interface/AddOns` directory: you should end up with `MalicesTweakSuite`, `MalicesTweakSuite_PartyCompass`, `MalicesTweakSuite_FieldGuideCoats`, `MalicesTweakSuite_MobInfoButton`, `MalicesTweakSuite_MinimapIcons`, `MalicesTweakSuite_NameplateHealth`, `MalicesTweakSuite_HawkWatch` and `MalicesTweakSuite_DispelWatch` folders.

See [CHANGELOG.md](CHANGELOG.md) for release notes.

## License

GPL-3.0. See [LICENSE](LICENSE).

## Modules

### Party Compass

Arrows pointing toward your party members, so you can find them at a glance. `/pcompass`

- **Standalone tile:** an arrow, name and distance for each party member. Move it in EllesmereUI's Unlock Mode, lay it out horizontally or vertically, and style the arrows, text and background.
- **Frame arrows:** a direction arrow on each EllesmereUI party and raid frame, with optional distance text.
- Distances in yards or meters. Works outside instances, where the game provides party positions.

### Field Guide Coats

*Needs [Field Guide Forever](https://www.curseforge.com/wow/addons/field-guide-forever). WoW Forever only.*  You don't need it installed to use this addon, this module just won't load without FGF. `/fgcoats`

Field Guide Forever marks silver, gold and shiny creatures, but it draws those marks on Blizzard's frames, which EllesmereUI replaces. This module puts them back, on EllesmereUI's frames:

![image](https://cdn.jsdelivr.net/gh/kk-on-gh/MalicesTweakSuite-Media@master/Screenshots/FGFLaurel.png)

- **Target portrait:** Field Guide's laurel around your target's portrait, with the shiny light sweep.
- **Nameplates:** Field Guide's quality mark beside the health bar.
- **Found coats:** optionally make coats you haven't collected on that creature yet glow, and fade the ones you have, so you know at a glance what's worth chasing.
- **Sound alert:** optionally play a sound when a coated creature's nameplate comes into range, with a sound per coat. Alert on any coat, only coats you haven't found on that creature yet, or only creatures you haven't recorded at all, with an optional repeat until you target it.
- Size, position and opacity options, plus a preview to set it all up without hunting for a shiny.

### MobInfo2 Button

*Needs [MobInfo2](https://www.curseforge.com/wow/addons/mobinfo2).* This module won't load without it.

EllesmereUI's minimap groups addon buttons, but it skips MobInfo2's, so it sits loose on the map. This module lets EllesmereUI group it with the rest. MobInfo2's own Show Minimap Button option still hides it.

### Minimap Icons

EllesmereUI's minimap groups addon buttons at one size, but some addons draw their icon at a fixed size and stick out. Force Icon Sizes shrinks those to match the rest, in the group and on the button row.

### Nameplate Health

Hides the health bar on friendly players' EllesmereUI nameplates while they're at full health. The name drops into the bar's place, and the bar comes back as soon as they're hurt. Needs EllesmereUI's friendly nameplates set to show health bars, not names only.

### Hawk Watch

*Hunters with the Summon Hawk talent.* Does nothing without it. `/hawkwatch`

A movable tile for Summon Hawk: which of your two hawks are out, how long each has left, and the cooldown Summon Hawk shares with Arcane Shot. Optionally outlines the tile in combat when a hawk is missing or the older one is about to leave.

### Dispel Watch

*Classes with a cure spell.* `/dispelwatch`

Click-to-cure buttons on EllesmereUI party and raid frames. A small button appears on a player's frame while they have a debuff you can remove, and clicking it with any mouse button casts the right cure. Clicks on the rest of the frame still work as before. Your EllesmereUI player and focus frames can get them too. Several debuff types at once stack, the most important on top.

It can also play a sound when such a debuff lands on you or your group, in combat too. The sound covers the debuffs on Dispel Watch's list, which it learns as you play (out of combat) or copies from Decursive. Ignore any debuff on the list to silence it; where the game allows it, its button is hidden too.

## Requirements

- EllesmereUI.
- WoW Forever. Field Guide Coats also needs Field Guide Forever, and MobInfo2 Button needs MobInfo2.

## Notes

- Not affiliated with EllesmereUI or Field Guide Forever. This addon contains none of EllesmereUI's code.
- Dispel Watch's optional Decursive Alert sound and its Decursive import read Decursive's own files and saved data while it's installed; nothing from Decursive is included.
- Party Compass's arrow art comes from Magic Quest Tracker (GPL v3). Field Guide Coats uses Field Guide Forever's laurel art (GPL-3.0-or-later). See the included notices.

## A few words

Malice's Tweak Suite is where I put the small things I wanted from EllesmereUI that it doesn't do (yet). If something breaks, feels awkward, or you've got an idea for it, I really want to hear about it. Bug reports, suggestions, and pull requests are all welcome.
