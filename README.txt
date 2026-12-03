Jmo Suite
=========
UI customization and quality-of-life tools for WoW Forever.
Project: https://www.curseforge.com/wow/addons/jmo-suite
License: MIT (see LICENSE.txt)

INSTALLATION
Extract the JmoSuite folder into World of Warcraft/_forever_/Interface/AddOns/.
The result must be Interface/AddOns/JmoSuite/JmoSuite.toc, not an extra nested folder.
Restart the game when installing a new addon; use /reload after updates.
Settings and saved layouts are stored by the game separately from this folder.
No other addons are required. Optional nameplate addons are supported when installed.

FEATURES
- Dark UI artwork, adjustable darkness, and readable window text.
- Movable mana/rage bars with character-specific layout and a matching drinking bar.
- Well Fed and campfire progress displays with confirmation when the buff arrives.
- Class buff, food, camp, tracking, weapon stone, and mage reagent reminders.
- Thin-bordered diminishing returns icons below enemy nameplates.
- Friendly nameplate width, party class icons, target arrows, and black nameplate borders.
- UI opacity controls, square minimap, and help/harm macro builder.
- Account-wide What's New popup with notes since the last version viewed.

COMMANDS
/jmo                  Open addon settings and feature toggles.
/jmo mana             Move or resize the mana/rage bar.
/jmo macros           Open the help/harm macro builder.
/jmo dr               Show DR positioning, size, and preview commands.
/jmo dr test          Preview DR icons for twenty seconds.
/jmo dr offset 0 -35  Place DR icons further below enemy nameplates.
/jmo dr size 32       Set DR icon size.
/jmo snooze           Pause buff reminders for five minutes.
/jmo resume           Resume reminders.
/jmo changes          Reopen update notes.
/swing                Toggle the built-in swing timer.
/swing show or hide   Enable or disable the built-in swing timer explicitly.
/jmoalpha             Open opacity controls.
/clear                Clear the selected chat window.
/rl                   Reload the UI.

DR TRACKING
50%, 25%, and IMM indicate the duration of the next CC in that category.
CC means an observed crowd-control effect is still active.
Grey timers prefixed with ~ are estimates, not confirmed enemy aura timing.
Readable enemy auras confirm applications; your targeted casts provide estimates
when the client hides aura details. Unobserved enemy/group casts cannot be reconstructed
reliably. Ground-targeted casts without a known victim are not assigned to an enemy.
Players are tracked by default; /jmo dr npcs on enables NPCs using the same PvP rules.
Disable another nameplate DR addon if you do not want duplicate displays.

COMPATIBILITY
Built for WoW Forever (Interface 16001). Other WoW game flavors are not supported.
Some changes to protected UI elements apply after combat ends.
Use the CurseForge project page to report problems, including the addon version,
character class, other relevant addons, and any Lua error captured by BugSack.
