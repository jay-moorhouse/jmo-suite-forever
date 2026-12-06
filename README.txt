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
- One Dark UI theme switch for all supported artwork, with readable window text.
- Buff icon borders match action-bar darkness; debuffs retain native borders and type colours.
- Bright red COMBAT badge attached below the player portrait.
- Movable mana/rage bars with character-specific layout and separate 64px food/drink countdown circles.
- Appearance > Show resource bar controls the resource bar and both gently pulsing circles.
- Food has a gold ring; drink has a blue ring. Each follows its own aura timer.
- The mana bar shows rounded estimated mana/second using the five-second rule.
  Pale-blue chevrons mean normal regen (one), recognized boosts (two), or drinking/Evocation (three).
  A recent mana-cost cast removes the normal chevron for five seconds; boosts take priority.
- Combat > Out-of-range spell coloring turns spell icons red when an enemy target is out of range.
  In-range icons retain their normal mana/usability colours. No range polling is added.
- Standalone windows and campfire progress are draggable outside combat; positions save per character.
- Charcoal surfaces with warm gold headings, primary actions and selected controls.
- Loot rolls start centered one-third up the screen. Drag the Loot rolls handle
  in Edit Mode, or Appearance > Loot roll position > Move / preview. Changes save
  immediately per character, separately from Blizzard layout presets; Reset restores
  the one-third position. Disable LootRollMover and /reload to use Jmo's positioning.
- Searchable settings grouped into Appearance, Reminders, Combat, Gathering and Tools.
- Left/right active buff icon columns with character-specific spell lists and positions.
- Combat > Warrior proc alerts shows glowing Overpower and Victory Rush icons from
  native proc signals or reactive spell usability, without an aura scan or WeakAuras.
  Move / preview saves the position per character. No proc countdown is guessed.
- Warriors get a gold pulsing Battle Shout icon only while missing the buff in combat.
  Any rank and caster count. Combat > Battle Shout warning toggles it; Move / preview
  saves its position per character. Uses Blizzard's native aura display, with no WeakAuras dependency.
- Standalone campfire progress display with confirmation when the buff arrives;
  active resting progress stays outside the reminder window.
- A small gold Well Fed gained alert appears on a newly observed buff and fades
  after a few seconds. Toggle it under Reminders; it never guesses when Well Fed will arrive.
- Class buff, food, camp, tracking, weapon stone, and mage reagent reminders.
- Food reminders have an Eat button for the suggested item; gathering tracking
  reminders appear only when neither herb nor mineral tracking is active, with
  separate Herbs and Minerals buttons so you choose which mode to activate.
- Class reminders have a Cast next buff button that targets yourself and updates
  as buffs arrive, one cast per click. Weapon-stone reminders have separate Main
  hand and Off hand buttons that use the suggested stone on that weapon slot.
  These secure action cards hide in combat and retain their snooze buttons.
- Armor reminders remember your last observed learned armor choice per character;
  hover Cast next buff to see the exact spell. Reminders share one compact window:
  scroll with the mouse wheel or scrollbar. One Snooze all 5m button stays below
  the list. Drag its header to move it; /jmo > Reminders > Move reminder window
  also opens a positioning preview. Position saves per character.
  The window hides when empty and in combat, and does not intercept Escape.
- Thin-bordered diminishing returns icons below enemy nameplates.
- Friendly nameplate width, party class icons, target arrows, and black nameplate borders.
- Combat > Nameplate modifications is the master switch for all Jmo plate changes,
  including borders, opacity, edge markers, friendly styles, widths, arrows and DR.
  Turning it off restores native appearance/settings and pauses herb/ore sparkles;
  individual feature choices stay saved for when you turn it back on.
- UI opacity controls, square minimap, and help/harm macro builder.
- Minimap terrain stays opaque when fading the UI to avoid black indoor maps.
- Native quest-item sparkles and optional glints on existing herb/ore interaction plates.
- Account-wide What's New popup with notes since the last version viewed.

LOOT AND GATHERING SPARKLES
Open /jmo for separate Quest item sparkles, Herb sparkles and Ore sparkles toggles.
Disable Forever Loot Sparkles and its Herbs & Ores companion when using Jmo's
replacement. Jmo does not need either addon or copy their code or assets.
Quest sparkles use the game's existing effect and preserve your outline mode.
Herb/ore glints only decorate an interaction target/nameplate already supplied by
the game. If no native interaction plate exists, there is no glint. They do not
automatically discover or highlight every nearby node.
Green means herbs, gold means ore, and grey means the game reports it unavailable.
Jmo never enables, disables or cycles Interact Key to create these glints, and
never forces interaction icons, nameplates, range or targeting arc. Glints hide
in combat and on targets that are not herbs or ore.
Older Jmo versions changed interaction settings and paused/resumed them while
moving, causing macro target/icon changes and object flicker. Those saved values
are restored once outside combat, preserving later manual/other-addon changes.
Normal quest sparkles do not use this targeting system. Quest sparkles can
require a full game restart to disappear after disabling. No automatic looting.

ONE-TIME SETTINGS SETUP
On first use, a one-time account-wide welcome prompt offers Review setup or Not
now. It waits until combat and the What's New window have finished. Reviewing
or dismissing it never applies settings; alts and reloads do not repeat it.
Open /jmo > Recommended settings setup to review the preset, then Apply setup.
Each setting and keybinding has its own checkbox. Checked means apply the listed
recommendation; unchecked means keep the current setting. All start selected,
with Select all / Select none shortcuts. Choices are remembered per character.
Restore previous settings before changing a setup that has already been applied.
Enables auto-loot, cooldown numbers, loss-of-control alerts, self combat text,
pings, the native damage meter, always-visible enemy and friendly player plates.
Sets camera follow to Never and requests a 2.6 maximum camera distance factor.
Disables the mature-language filter and native Cooldown Manager.
Middle Mouse ping and the Ctrl+V friendly-name/bar shortcut are separate opt-ins.
The friendly-name feature is enabled only if both Ctrl+V and Friendly player
nameplates are selected; otherwise the shortcut can be bound without changing
the unchecked nameplate setting. Enable the feature separately under Combat to
use it. Only selected bindings are saved to the current keybinding set.
Unsupported or rejected selected settings are reported.
No settings are applied at installation or kept enforced by this setup module.
Restore previous settings uses this character's saved setup backup and keeps
later manual setting/binding changes where possible. Setup runs outside combat.

SHARED EDIT MODE LAYOUT
Open /jmo and click Import Jmo layout. Blizzard's import dialog is filled with the
bundled layout: review its name and click Import to create a separate layout.
You can then select Jmo layout in Edit Mode. No layout is imported automatically.
The preset includes Edit Mode frame/bar placement, sizes and row counts.
It does not include action-slot contents, keybindings or other addons' settings.
Different resolutions and UI scales may need position adjustments after importing.

COMMANDS
Open /jmo and search for a feature or tool, or choose a category. Configuration
buttons sit beside their features. Recommended settings and layout import are
under Get started; macro builder, update notes and utilities are under Tools.
Commands below are optional shortcuts.

/jmo                  Open addon settings and feature toggles.
/jmo mana             Move or resize the mana/rage bar.
/jmo indicators       Choose buffs for the left/right icon columns and preview/move them.
/jmo indicators lock  Finish positioning and hide the previews.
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

ACTIVE BUFF INDICATORS
Drag spells into the Left or Right list, or enter a spell name, ID, or spell link.
Spells from other classes are supported: Rejuvenation cast on you by any druid counts.
Blizzard's native aura display stacks the icons vertically in list order while
their buffs are on you, with remaining buff duration and stacks, including in combat.
Same-name rank/cast/buff IDs are grouped using client data. The ability's cooldown
is not shown after its buff ends. No other addon is needed.
The arrow beside a list entry moves it to the other side; X removes it.
Move / preview unlocks both columns; /jmo indicators lock finishes positioning.
The game owns live aura state and rendering; the suite configures the display
outside combat and never reads restricted aura values. No cast-based timers are guessed.

DR TRACKING
50%, 25%, and IMM indicate the duration of the next CC in that category.
CC means an observed crowd-control effect is still active.
Grey timers prefixed with ~ are estimates, not confirmed enemy aura timing.
Targeted queries for readable CC spells confirm applications, including during combat;
the tracker does not enumerate restricted debuff lists. Your targeted casts, pet casts
and readable group casts with a readable enemy target provide estimates when the
client hides aura details. Unknown group casts and unseen CC cannot be reconstructed
reliably. Ground-targeted casts without a known victim are not assigned to an enemy.
Losing access to a previously visible CC marks its timing uncertain instead of treating
it as a dispel. Miss feedback outside the cast's immediate result window is ignored.
Players are tracked by default; /jmo dr npcs on enables NPCs using the same PvP rules.
Disable another nameplate DR addon if you do not want duplicate displays.

COMPATIBILITY
Built for WoW Forever (Interface 16001). Other WoW game flavors are not supported.
Some changes to protected UI elements apply after combat ends.
Use the CurseForge project page to report problems, including the addon version,
character class, other relevant addons, and any Lua error captured by BugSack.
