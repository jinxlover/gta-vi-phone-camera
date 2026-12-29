# Phone Camera for GTA VI

Everything for the in-game phone camera in one free, single-player mod.

**Questions, ideas or complaints? Join the Discord: https://discord.gg/E8ymZpxKNc**

| | |
|---|---|
| ![Sitting on the hood at dusk](images/sitting-on-the-hood.png) | ![Lying on the hood, seen from above](images/lying-on-the-hood.png) |

*Both taken in the game with this mod.*

![Two of the poses for two](images/with-your-partner.jpg)

*Two of the 13 poses with your partner, in the game, seen through the phone (brightened).*

## New in 1.3.1

- **Your partner joins the photo shoot.** Is Jason or Lucia with you when you start one on foot? They pose too, in their own clothes. 13 poses for two: hugs, hand in hand, arms crossed, showing off.
- **Hold the left stick click** to send them away and pose alone. Hold it again to call them back.
- The camera keeps both of you in the picture.

**Coming from 1.0?** Extract the new zip over the old one. Your settings and your Discord address stay.

## What it does

- **Photo shoot:** you pose while the camera floats free. Lean on your car, sit or lie on the hood, or just stand there, alone or with your partner.
- **14 more faces** in selfies and photo shoots: Wink, Grillz, Hyped, Screaming, Kiss, Crybaby, Puking, Electrocuted, Panic, Terrified, Stoned, Headbanger, Furious and Zombie.
- **Look at the camera** in every pose, or look away.
- **The phone camera works in cars and on bikes,** plus quick driving selfies without the phone.
- **Your photos stay in your game,** like normal phone photos. If you want, they can also post themselves to your own Discord channel. That's off until you set it up.

## Install

You need [VISE](https://github.com/letilav0/VISE/releases/latest), the mod loader, and game build 1.0.2.1.

1. Close the game.
2. Download `GTA-VI-Phone-Camera-1.3.1.zip` from [Releases](https://github.com/jinxlover/gta-vi-phone-camera/releases/latest).
3. Extract it into the folder with your runner's `.exe`, so its `plugins` and `scripts` folders merge with the ones already there.

## Photo shoot buttons

Take out the phone and open the camera (not the selfie side).

| PlayStation | Xbox | Keyboard | What it does |
|---|---|---|---|
| Square | X | P | Start, then next face |
| Left stick click | Left stick click | Z | Next pose |
| Hold left stick click | Hold left stick click | Hold Z | Alone, or with your partner again |
| Right stick click | Right stick click | X | Look at the camera, or away |
| Sticks | Sticks | WASD and IJKL | Move and aim the camera |
| L1 / R1 | LB / RB | Q / E | Camera down / up |
| D-pad up / down | D-pad up / down | Arrow keys | Zoom |
| D-pad left / right | D-pad left / right | | The phone's own filters |
| R2 | RT | | Take the photo |
| Circle | B | Backspace | Stop |

**More selfie faces:** in the selfie camera, keep pressing D-pad right (or the right arrow key).

**Driving selfie:** in a vehicle, hold D-pad right to open the camera, tap it for a photo, and hold it again to stop.

## Post photos to your Discord (optional)

1. In Discord: channel settings > Integrations > Webhooks > New Webhook > Copy Webhook URL.
2. In your runner's `plugins` folder, make a folder called `photo-capture`. Put a text file called `webhook.txt` in it with only that address inside.

Keep that address private: anyone who has it can post in your channel.

**What goes online:** once you add an address, each new photo you take with the in-game phone is sent to that Discord channel. The mod sends nothing else, and nothing to me. Without an address it tells you once that the photo wasn't posted, and nothing is sent.

## Good to know

- Played on Vodka Continued with VISE 0.7.1 and a PS5 controller. **Newer VISE, other runners and Xbox pads should work, but haven't been played yet.** The partner poses were played as Jason with Lucia joining, not yet the other way round. Tell me on Discord how it goes.
- Your partner joins when they're within 30 meters, on their feet, and there's level ground for two. The poses on cars and bikes are for one: hold the left stick click to get to them.
- Avoid VISE 0.8.0: the photo shoot can't work on it.
- Something wrong? Post `vise.log` from your runner's folder in the Discord.
- To remove it, delete `scripts/photo_capture.luau`, `scripts/photo_capture`, `plugins/photo-capture.asi`, `plugins/phone-in-car.asi`, `plugins/pad-raw.asi` and `plugins/photo-capture`.

## Credits

By jinxlover, built with Claude (AI). Thanks to letilav0 for [VISE](https://github.com/letilav0/VISE).

Free to use. Please link here instead of reuploading, and don't sell it. This is an unofficial fan mod, not affiliated with Rockstar Games or Take-Two. It contains no game files. Single player only.
