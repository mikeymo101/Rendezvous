# Rendezvous

**Missions for two.** A couples iPhone app: drop a pin, set a timer, and send your partner on a mission. They get there, prove it, and earn hearts to spend in a shared rewards vault.

## Why it exists
A playful way for couples to send each other on small real-world quests (coffee runs, sunset meetups, date nights) with a game-style radar and rewards.

## Status (v1, demo mode)
Runs fully on one phone/Simulator with a simulated partner ("Sam") who walks toward the current objective. No backend yet.

| Works now | Not yet |
|---|---|
| Dark radar map (Apple Maps), partner blip, waypoint pins | Real partner pairing and sync between two phones |
| Create missions: pin, timer, heart reward, photo or arrival proof | Sign-in |
| Arrival check (geofence) and photo proof | App Store build |
| Approve missions, earn hearts, redeem rewards | |

## Run it
Needs Xcode 16+ and [xcodegen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```
cd ~/Projects/rendezvous
xcodegen generate
open Rendezvous.xcodeproj
```
Pick an iPhone simulator and press Run. In the Simulator, set **Features → Location → Custom Location** to `39.7392, -104.9903` (Denver) so the demo partner and missions are nearby.

## Layout
| Folder | What |
|---|---|
| `Rendezvous/` | App: models, `AppState` (all logic, `// SYNC:` marks backend hooks), views |
| `Shared/` | Code shared between the app and the Live Activity widget |
| `project.yml` | xcodegen spec; the `.xcodeproj` is generated from it |
