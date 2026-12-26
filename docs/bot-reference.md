# MiniLoseControl reference

## What it does

Shows a single square icon while you are crowd controlled, with a cooldown swipe and
a countdown number. There is no text label. Blizzard's silver icon border is on by default,
and a coloured border is off by default. It only tracks your own character.

## Facts

| Item | Value |
| --- | --- |
| Version | 1.1.1 |
| Author | Verz |
| Interface versions (TOC) | 120107, 120105, 120100, 16001, 50504 |
| Saved variables | MiniLoseControlDB |
| Slash commands | /minilosecontrol, /mlc (both open the settings panel) |
| Options location | Game options -> AddOns -> MiniLoseControl |
| Bundled libraries | MiniFramework only |
| External dependencies | None |

## Features

- The game's own loss of control data decides what is shown, so there is no spell list
  to edit. When several effects are active, the one the game ranks first is shown.
- Effects the game marks as an alert show for 1.5 seconds, the same as Blizzard's own
  alert. An alert gives way to a full effect. It only covers a full effect that has a lower
  priority, or the same priority and less time left.
- An effect with no duration shows the icon without a countdown.
- The icon ignores the mouse unless Test is on.

## Settings

The header carries a **Test** button and a **Reset to Defaults** button. Test shows a
sample icon that can be dragged. Click it again to stop. It also stops when you enter
combat, and it cannot be started during combat. Reset restores every setting and the icon's position after a confirmation.

| Setting | Type | Default | Notes |
| --- | --- | --- | --- |
| Show numbers | checkbox | on | The seconds left, sized to the icon. |
| Show swipe | checkbox | on | The dark cooldown swipe. |
| Silver border | checkbox | on | Keeps the silver border that is part of Blizzard's icon art. Off crops it away. Added in 1.1.0. |
| Coloured border | checkbox | off | A thin border around the icon. Called Show border before 1.1.0. |
| Border colour | colour swatch | black | Only visible when Coloured border is on. |
| Hide Blizzard's alert | checkbox | on | Unticking it brings the alert back, unless it is turned off in the game's own options. |
| Icon size | slider | 64 | 20 to 200. |

## Version-gated behavior

- On a client without the loss of control API the addon does nothing, and the slash
  commands and settings panel are not created.
- On Midnight clients the settings panel cannot be opened during combat. The slash
  command prints "Can't do that during combat." instead.

## Troubleshooting

| Symptom | Likely cause |
| --- | --- |
| No swipe or countdown on the icon | On retail and WoW Forever, versions before 1.1.1 could not show them. Update the addon, then check Show numbers and Show swipe are on. |
| Cannot move the icon | Click Test in the options, then drag it. |
| The icon only flashes for some effects | The game marks those effects as alerts. |
| Blizzard's alert shows in Edit Mode | Expected. Edit Mode shows a sample of every element. |
| Blizzard's alert shows after leaving Edit Mode | Leaving Edit Mode while crowd controlled can show it until the effect ends, even with hiding on. |
