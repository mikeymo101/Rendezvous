# Rendezvous

**Missions for two.** A couples iPhone app: drop a pin, set a timer, and send your partner on a mission. They get there, prove it, and earn hearts to spend in a shared rewards vault.

## Why it exists
A playful way for couples to send each other on small real-world quests (coffee runs, sunset meetups, date nights) with a game-style radar and rewards.

| Radar | Missions | Rewards | Couple |
|---|---|---|---|
| ![](docs/screenshots/radar.png) | ![](docs/screenshots/missions.png) | ![](docs/screenshots/rewards.png) | ![](docs/screenshots/couple.png) |

## Status (v1 + pairing)
Two phones pair with a couple code and stay in sync through Supabase. Without a backend (or with `-demo YES`) it runs on one phone with a simulated partner ("Sam").

| Works now | Not yet (v2) |
|---|---|
| **Pairing**: one person starts a couple and shares the code (`RDV-1234`), the other joins. No sign-up: each install is an anonymous account | Alerts when the app is fully closed (needs APNs push) |
| **Live sync**: missions, Start, Picked Up, proof submitted, Approve, and hearts update on both phones within a second | Partner's real location (the blip on the radar is still simulated) |
| Alerts on the other phone: 📬 new mission, 🎯 they're on it, 🛍️ picked up, 📸 finished, ❤️ hearts paid (while the app is open or in the background) | Proof photos syncing (only the status syncs; the photo stays on the phone that took it) |
| Dark radar map (Apple Maps), waypoint pins, two-stop missions (required pickup, optional meet spot) | Rewards catalog syncing (each phone has its own list; the hearts balance does sync) |
| Address search or tap-to-drop with auto address | Hosted Supabase project (runs against local Supabase for now) |
| Timer that starts when the receiver taps **Start**, heart reward, bonus reward, photo or arrival proof | App Store / TestFlight build |
| Geofence arrival check, Lock Screen / Dynamic Island countdown (Live Activity) | |
| Server rules: only the two of you see your missions, a third person can't join, only the sender can approve, hearts only change through approve and redeem | |

## Look
Neon-sunset crime-game HUD: heavy condensed italic headlines, outlined on-map text, subtitle-style briefings. A tribute to the genre; no Rockstar/GTA names, fonts or art.

## Run it
Needs Xcode 16+, [xcodegen](https://github.com/yonaskolb/XcodeGen), the Supabase CLI and a Docker runtime (OrbStack or Docker Desktop).

**1. Start the backend** (local Supabase on port 55321; the first run downloads images):
```
cd ~/Projects/rendezvous
supabase start -x studio,imgproxy,edge-runtime,logflare,vector,supavisor,mailpit
```
This applies `supabase/migrations/` automatically. To reset the data: `supabase db reset`.

**2. Build and open:**
```
cd ~/Projects/rendezvous
xcodegen generate
open Rendezvous.xcodeproj
```

**3. Try it on two Simulators.** Run on one iPhone simulator, then switch the run destination to a second simulator and Run again. Both stay open.
- Phone 1: enter your name, tap **Start a couple**, note the code.
- Phone 2: enter a different name, type the code, tap **Join**.
- Send a mission from one, tap **Start Mission** on the other, and watch the first phone get "🎯 … is on it". Tap **Allow** on the notification prompt on both.

Set **Features → Location → Custom Location** to `39.7392, -104.9903` (Denver) so missions are nearby.

**Real iPhones** can't reach `127.0.0.1` on your Mac. Point `Config/Backend.xcconfig` at a hosted Supabase project (URL and anon key), push the migration with `supabase link` + `supabase db push`, and turn on **Anonymous sign-ins** under Authentication → Sign In / Providers.

### Debug launch arguments
| Argument | Effect |
|---|---|
| `-demo YES` | Single-phone demo with simulated partner "Sam" (no backend) |
| `-demoSend YES` | Demo: send a test mission that Sam starts 6 seconds later |
| `-pairName Mike -pairCode NEW` | Auto-create a couple on launch |
| `-pairName Sam -pairCode RDV-1234` | Auto-join that couple on launch |
| `-autoSend YES` | Send a "Taco Run" once paired |
| `-autoStart YES` / `-autoFinish YES` | Receiver auto-starts, then auto-checks-in |
| `-autoApprove YES` | Sender auto-approves finished missions |
| `-tab 1` / `2` / `3` | Open Missions, Rewards or Couple |

Run the whole loop hands-free on two simulators: phone A with `-pairName Mike -pairCode NEW -autoSend YES -autoApprove YES`, then phone B with `-pairName Sam -pairCode <code> -autoStart YES -autoFinish YES`.

The Live Activity starts when the app has an active timed mission. Background the app to see it in the Dynamic Island (shows reliably on a real iPhone; the Simulator often hides it from screenshots).

## Layout
| Folder | What |
|---|---|
| `Rendezvous/` | App: models, `AppState` (all logic, live and demo modes), `SyncService` (Supabase), views |
| `supabase/` | Local Supabase config and the schema migration (tables, security rules, approve/redeem functions) |
| `Config/Backend.xcconfig` | Which Supabase the app talks to |
| `RendezvousWidget/` | Live Activity UI (Lock Screen + Dynamic Island) |
| `Shared/` | `MissionAttributes`, shared by app and widget |
| `project.yml` | xcodegen spec; the `.xcodeproj` is generated from it |
