# Rendezvous

**Missions for two.** A couples iPhone app: drop a pin, set a timer, and send your partner on a mission. They get there, prove it, and earn hearts to spend in a shared rewards vault.

## Why it exists
A playful way for couples to send each other on small real-world quests (coffee runs, sunset meetups, date nights) with a game-style radar and rewards.

| Radar | Missions | Rewards | Couple |
|---|---|---|---|
| ![](docs/screenshots/radar.png) | ![](docs/screenshots/missions.png) | ![](docs/screenshots/rewards.png) | ![](docs/screenshots/couple.png) |

## Status (v1, demo mode)
Runs fully on one phone/Simulator with a simulated partner ("Sam") who walks toward the current objective. No backend yet.

| Works now | Not yet |
|---|---|
| Dark radar map (Apple Maps), partner blip, waypoint pins | Real partner pairing and sync between two phones |
| Two-stop missions: required **pickup** pin, optional **meet** pin, dotted route, step 1 → step 2 | Sign-in |
| Address search (Apple Maps autocomplete) or tap-to-drop with auto address | |
| **Start Mission**: missions arrive "not started"; the receiver taps Start, the clock begins, the sender gets a "🎯 they're on it" notification (simulated in demo) | Notifications reaching the *other* phone (needs pairing + push) |
| Timer, heart reward, bonus reward, photo or arrival proof | |
| Arrival check (geofence) and photo proof | App Store build |
| Approve missions, earn hearts, redeem rewards, full-screen "Mission Complete" moment | |
| Lock Screen / Dynamic Island countdown (Live Activity) | |

## Look
Neon-sunset crime-game HUD: heavy condensed italic headlines, outlined on-map text, subtitle-style briefings. A tribute to the genre; no Rockstar/GTA names, fonts or art.

## Run it
Needs Xcode 16+ and [xcodegen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```
cd ~/Projects/rendezvous
xcodegen generate
open Rendezvous.xcodeproj
```
Pick an iPhone simulator and press Run. In the Simulator, set **Features → Location → Custom Location** to `39.7392, -104.9903` (Denver) so the demo partner and missions are nearby.

Debug: launch with `-demoSend YES` to send a test mission that "Sam" starts 6 seconds later (fires the notification).

Tip: launch with `-tab 1` (Missions), `-tab 2` (Rewards) or `-tab 3` (Couple) to open a specific tab.

The Live Activity starts when the app has an active timed mission. Background the app to see it in the Dynamic Island (shows reliably on a real iPhone; the Simulator often hides it from screenshots).

## Layout
| Folder | What |
|---|---|
| `Rendezvous/` | App: models, `AppState` (all logic, `// SYNC:` marks backend hooks), views |
| `RendezvousWidget/` | Live Activity UI (Lock Screen + Dynamic Island) |
| `Shared/` | `MissionAttributes`, shared by app and widget |
| `project.yml` | xcodegen spec; the `.xcodeproj` is generated from it |
