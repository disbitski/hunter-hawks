<p align="center">
  <img src="docs/icon.png" width="64" alt="Hunter Hawks icon">
</p>

<h1 align="center">Hunter Hawks</h1>

<p align="center">
  A <b>WoW Forever</b> addon that moves your hunter hawks from under your player frame onto your target's nameplate, as the first icons in the debuff row, with a live countdown. It works in combat.
</p>

---

## Screenshots

**In combat with a target:** both hawks lead the debuff row, ahead of Hunter's Mark and your other debuffs, each with its own countdown.

<p align="center">
  <img src="docs/nameplate.png" alt="Two hawk icons with 12 and 18 second countdowns at the front of the nameplate debuff row, followed by Hunter's Mark and another debuff">
</p>

**No target:** the hawks go back to their usual spot under the player frame.

<p align="center">
  <img src="docs/totems.png" alt="Two round hawk timers showing 7 s and 13 s under the player frame, next to the pet frame">
</p>

## Why

In WoW Forever, your hawks show as small round timers under your player frame (Blizzard's Totem frame). In a fight your eyes are on the enemy, not your portrait. Hunter Hawks puts the hawks in the nameplate debuff row, the row where Hunter's Mark sits, so you can track everything on the mob in one place.

## Features

- **Hawks first.** The hawks are always the first icons in your target's nameplate debuff row.
- **Countdown on each hawk.** Each hawk has a cooldown swipe and a seconds counter, in the same style as Blizzard's nameplate debuffs.
- **Nameplate works as normal.** Hunter's Mark, stings and every other debuff still show. They slide right to make room for the hawks and slide back when the hawks expire.
- **Built for combat.** Forever runs on the Midnight client, which hides combat data from addons. Hunter Hawks is built to work inside those limits (see [How it works](#how-it-works)).
- **Falls back when there's nowhere to go.** With no target, or a target whose nameplate is hidden or off-screen, the hawks go back to their normal spot under your player frame, so the timers are always somewhere you can see them.
- **Doesn't block clicks.** The icons ignore the mouse, so clicking the nameplate still targets the mob.
- **Matches Blizzard's look.** It uses Blizzard's own nameplate aura template, so the hawks look like the other debuffs and follow your nameplate aura size setting.

## Install

1. Download this repo: **Code → Download ZIP**.
2. Copy the **`HunterHawks`** folder (the one with `HunterHawks.toc` inside) into your WoW Forever AddOns folder, for example:
   ```
   World of Warcraft\_forever_\Interface\AddOns\HunterHawks
   ```
   The folder must be named exactly `HunterHawks`. Don't copy the whole `hunter-hawks-main` folder.
3. Restart the game. **Hunter Hawks** shows up in cyan, with a hawk icon, in your AddOns list.

If the addon list marks it "out of date", tick **Load out of date AddOns**.

## Commands

| Command | What it does |
| --- | --- |
| `/hawks test` | Shows two practice hawks on your target for 30 seconds, to check the look out of combat |
| `/hawks on` / `/hawks off` | Turns the addon on or off |
| `/hawks shift` | Switches between pushing debuffs right and letting the hawks hang off the left edge of the nameplate |
| `/hawks original` | Toggles hiding the icons under your player frame while the hawks are on a nameplate |
| `/hawks size <0.5–3>` | Makes the hawk icons smaller or bigger |
| `/hawks spacing <0–20>` | Sets the gap between hawks, in pixels |
| `/hawks reset` | Restores the default settings |
| `/hawks debug` | Prints what the addon sees, for bug reports |

`/hunterhawks` works the same as `/hawks`. Settings save per account.

## How it works

WoW Forever runs on the Midnight client, where totem info (icon, timer, spell) is a *secret value* to addons in combat. Addons can pass secret values to display functions but can't read, compare or do math on them. An addon that reads totem data directly stops working once a fight starts.

Hunter Hawks avoids that:

1. **Blizzard decides which hawks are up.** Blizzard's own `TotemFrame` is allowed to read secrets. The addon hooks its update and copies its list of active slots, which are plain values.
2. **Secret values go straight to display.** Each hawk's icon goes from `GetTotemInfo` to `Texture:SetTexture`. Its timer goes from `GetTotemDuration` to `Cooldown:SetCooldownFromDurationObject`. Both calls accept secret values, so the addon never reads them.
3. **The nameplate is only re-anchored, not replaced.** The addon puts its icons just in front of the target nameplate's `DebuffListFrame` and moves that list right by their width. Blizzard still builds and updates every debuff itself, and the original anchor goes back as soon as the hawks are gone or you change target.

## Compatibility

- **Game:** WoW Forever (interface `16001`, the Midnight-based client).
- **Nameplates:** Blizzard's default nameplates. Nameplate replacement addons (Plater, etc.) aren't supported yet; open an issue if you'd like one added.
- **What gets moved:** everything in the Totem frame. For hunters that's the hawks. The addon can't tell totems apart in combat because the spell ID is secret.

## Troubleshooting

- **The hawks don't appear on the nameplate.** Check that enemy nameplates are turned on, that you have a target, and that `/hawks on` is set. Run `/hawks test` to check placement.
- **Something looks off.** Run `/hawks debug` and paste the output into an [issue](../../issues).

## License

Hunter Hawks original project code is available under the [MIT License](LICENSE).
Copyright (c) 2026 Dave Isbitski.

Third-party components retain their own licenses and notices. The MIT license
does not cover third-party game artwork, content, names, logos, or trademarks
shown in screenshots or referenced by the addon, including World of Warcraft
content. Those remain with their respective owners; this repository does not
grant permission to reuse them.
