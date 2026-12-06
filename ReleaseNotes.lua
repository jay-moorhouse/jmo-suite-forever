-- Generated from release/notes.json by release/Build-Release.ps1.
local _, Suite = ...
Suite.ReleaseNotes = {
    {version = "2.21.0", changes = {
        "Added out-of-range spell coloring: action-bar icons turn red when your enemy target is out of range, and return to their normal mana/usability colors in range.",
        "The mana bar now shows rounded estimated mana regeneration per second. Pale-blue chevrons show normal regeneration (one), recognized boosts such as Innervate or Read Leyline (two), and drinking or Evocation (three). Recent mana-cost casts show no chevron unless boosted.",
        "Food and drink now have separate gently pulsing countdown circles: gold for food and blue for drink. Each follows its own aura timer; food-only progress also works on warrior rage bars.",
        "Standalone Jmo windows and the campfire countdown are draggable outside combat, with positions saved per character. The reminder window can be dragged directly by its header.",
        "Fixed food and other reminders failing to open the reminder window on their own. Passive reminders no longer consume Escape before the game menu.",
        "Debuffs retain their original borders and colored type indicators while dark mode is enabled.",
        "Fixed native active-buff indicator rebuilds when adding spells or changing appearance, and aligned live/preview icon borders with the full icon edges.",
        "Improved handling of restricted aura data outside combat so reminders do not use unavailable or stale buff snapshots.",
    }},
    {version = "2.20.0", changes = {
        "Reminders now share a compact scrolling window with one Snooze all 5m button. Move it through /jmo > Reminders; its position saves per character.",
        "Reminder actions can eat the suggested food, cast a missing self buff, apply a weapon stone, or enable gathering tracking. Either herbs or minerals satisfies the tracking reminder.",
        "Refreshed the interface with charcoal surfaces, warm gold accents, consistent controls, searchable settings, and inline configuration buttons.",
        "Added a first-run recommended-settings setup with individual checkboxes, one-time application, and restoration of previous settings.",
        "Added independent switches to hide the resource bar and disable all Jmo nameplate modifications while preserving individual feature choices.",
        "Added a larger circular drinking indicator with a blue remaining-time ring and an additional food icon when also eating. Removed the unreliable Well Fed countdown; a small alert confirms when Well Fed is gained.",
        "Campfire progress remains a separate display. Weapon and gathering reminder cards now size and align consistently; armor reminders remember your last learned armor choice and detect higher ranks.",
        "Active buff columns use Blizzard's native aura display for combat visibility, support spell ranks, and accept buffs cast by other players.",
        "Added a movable missing Battle Shout warning and glowing Overpower / Victory Rush alerts for warriors, without a WeakAuras dependency.",
        "Loot rolls default to one-third up the screen, with a draggable handle in Edit Mode and a Jmo preview. Disable LootRollMover to use Jmo's positioning.",
        "Added the bundled Jmo Edit Mode layout import and a clearer combat badge beneath the player portrait.",
        "Fixed indoor minimap blackouts, nameplate toggle/restoration issues, and control styling errors. Gathering glints no longer change interaction targeting; they require an existing game-provided interaction plate.",
    }},
    {version = "2.19.0", changes = {
        "Initial public package of Jmo Suite for WoW Forever, licensed under MIT.",
        "Customize the dark UI, UI opacity, minimap and nameplate features through /jmo.",
        "Move and resize the mana/rage bar with /jmo mana; layouts save separately per character, with a matching drinking countdown above mana.",
        "Choose buff, food, campfire, tracking, weapon stone and mage reagent reminders; /jmo snooze pauses reminders for five minutes.",
        "Track diminishing returns beneath enemy nameplates with thin borders. /jmo dr lists size, offset and preview commands; grey ~ timers are estimates.",
        "Use /jmo macros for help/harm macros and /swing to toggle the built-in swing timer.",
        "What's New appears once per account after an update and includes skipped releases. /jmo changes reopens the notes.",
    }},
    {version = "2.18.0", changes = {
        "Added diminishing returns tracking below enemy nameplates with thin black borders and 50% / 25% / IMM labels.",
        "Added adjustable DR icon size, offsets and a preview through /jmo dr.",
        "Estimated DR timers are grey and marked with ~ when enemy aura details are unavailable.",
    }},
    {version = "2.17.4", changes = {
        "Fixed overdarkened micro-menu symbols while keeping the dark background.",
        "Simplified theme handling and removed outdated settings notices.",
    }},
    {version = "2.17.2", changes = {
        "Added a drinking countdown above the mana bar, matching its size, blue fill, dark background and beveled border.",
        "The drinking bar moves and resizes with the mana bar and hides when drinking stops.",
    }},
    {version = "2.16.2", changes = {
        "Added /swing to toggle the built-in swing timer; /swing show and /swing hide set it explicitly.",
        "Removed the experimental mana regeneration label and five-second-rule tracking.",
    }},
    {version = "2.15.1", changes = {
        "Mana and rage bar positions and sizes now save separately for each character.",
        "Warriors show rage; mana classes show mana, including while shapeshifted.",
        "Added a beveled action-button border that follows the dark UI theme.",
    }},
    {version = "2.14.1", changes = {
        "Added separate missing-rune warnings for learned mage teleport and portal spells.",
        "Fixed dark styling for stance bar buttons and background artwork.",
    }},
    {version = "2.13.0", changes = {
        "Added Well Fed and campfire countdown bars with a Ready message when the actual buff arrives.",
    }},
}
