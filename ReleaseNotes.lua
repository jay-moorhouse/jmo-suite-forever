-- Generated from release/notes.json by release/Build-Release.ps1.
local _, Suite = ...
Suite.ReleaseNotes = {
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
