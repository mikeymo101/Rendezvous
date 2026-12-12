# SideQuest — GTA-Style Couples Mission App (iOS / SwiftUI)

A native iPhone app inspired by *Send GTA Missions* and *GTA 6*, built with **SwiftUI**, **Google Maps SDK for iOS**, **CoreLocation**, and **ActivityKit** (Dynamic Island & Lock Screen mission countdowns).

## Features Included
- **GTA Dark Neon Radar (`RadarMapView.swift`)**: Custom `GMSMapStyle` dark/neon minimap, live partner location blip, mission waypoint pins, and a GTA-style active mission HUD.
- **Timed Missions & Geofencing (`LocationManager.swift`, `CreateMissionView.swift`)**: Drop a pin on the map, set a countdown timer (15m to 24h), assign `+❤️` points or a direct reward, and verify arrival via geofence or photo proof.
- **Dynamic Island & Lock Screen Timer (`MissionLiveActivity.swift`)**: Real-time `ActivityKit` countdown widget.
- **18+ Rewards Vault (`RewardsVaultView.swift`)**: Built-in **Sweet**, **Pamper**, and **Intimacy** reward tiers, plus custom partner-created rewards.
- **Live Location Stealth Toggle (`PairingSettingsView.swift`)**: Couples can pause/resume live radar sharing anytime.
- **Built-in Simulator Demo Mode**: Runs immediately in Xcode Simulator with simulated partner movement so you can test the entire UI before connecting Firebase/Supabase.

---

## Xcode Setup (5 Minutes)

1. **Create a new Xcode Project**:
   - Open Xcode -> **File -> New -> Project -> iOS App**.
   - Product Name: `SideQuestApp`
   - Interface: **SwiftUI**, Language: **Swift**, Minimum Deployment: **iOS 16.2+**.
2. **Drag & Drop Source Files**:
   - Drag the `SideQuestApp/` folder from this archive into your Xcode project (check *"Copy items if needed"* and *"Create groups"*).
   - Replace your default `Info.plist` entries with the keys from `Info.plist` included here.
3. **Install Google Maps SDK via Swift Package Manager**:
   - In Xcode: **File -> Add Package Dependencies...**
   - URL: `https://github.com/googlemaps/ios-maps-sdk`
   - Add `GoogleMaps` to your main app target.
4. **Add Your Google Maps API Key**:
   - Open `SideQuestApp.swift` and replace `"YOUR_GOOGLE_MAPS_API_KEY"` with your key from [Google Cloud Console](https://console.cloud.google.com/) (enable **Maps SDK for iOS**).
5. **Enable Dynamic Island / Live Activities (Optional)**:
   - In your target's `Info.plist`, set `NSSupportsLiveActivities` = `YES`.
   - Add a **Widget Extension** target in Xcode and include `MissionLiveActivity.swift` in both the App and Widget targets.
6. **Connect Real-Time Backend (Firebase or Supabase)**:
   - Currently `AppState.swift` runs in local Demo Mode. Replace the `// TODO: Sync with Firebase/Supabase` methods in `AppState.swift` with Firestore listeners or Supabase Realtime channels keyed by `coupleRoomId`.

---

## App Store 18+ Submission Checklist
- **Age Rating**: Select **18+** in App Store Connect and check *Mature or Suggestive Themes* and *Sexual Content or Nudity* (Infrequent/Mild).
- **Guideline 1.1.4**: Keep default presets and App Store screenshots tasteful (use *"Intimacy"*, *"Bedroom Pass"*, *"Spicy Date Night"* rather than explicit descriptions).
- **Guideline 1.2 (Photo Proof)**: Keep the included Delete/Report button on photo proof submissions.
- **IP / Trademark**: Do not use "GTA", "Grand Theft Auto", or "Rockstar" in your App Store title, subtitle, or keywords.
