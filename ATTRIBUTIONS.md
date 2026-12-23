# Attributions & Data Sources — KZ Drive 3D

KZ Drive 3D incorporates geographic reference data, official road numbering, and original procedurally synthesized assets covering the Republic of Kazakhstan.

## Geographic & Cartographic Data
- **Administrative Boundaries (Post-2022 20 regions incl. Abai, Jetisu, Ulytau)**
  - Source reference: UN OCHA HDX COD-AB Kazakhstan (CC BY-IGO) & Natural Earth 1:10m Cultural Vectors (Public Domain).
  - Simplified low-vertex outlines authored specifically for real-time mobile rendering in `godot_project/data/kazakhstan_map.json`.
- **Cities, Landmarks, Airports, Rivers & Lakes**
  - Coordinates referenced from public geographic gazetteers and OpenStreetMap contributors (`https://www.openstreetmap.org/copyright`, ODbL 1.0) / GeoNames (CC BY 4.0).
  - Includes 24 airports (real IATA/ICAO codes), major rivers & basins (Irtysh, Ural, Syr Darya, Ili, Ishim, Caspian Sea, Aral Sea, Lake Balkhash, Lake Alakol, Lake Zaysan), and iconic landmarks.
- **National Highway Network (`KAZ01`–`KAZ09` & WE–WC Corridor)**
  - Uses Kazakhstan's updated national highway numbering (with legacy `M32/M36/M39` aliases included for familiarity).
- **Railways**
  - Simplified corridors representing Turksib, Trans-Kazakhstan, North–South / NCTR, and Middle Corridor (TITR).

## Trademarks & Original Branding
- Fuel stations, shops, malls, and vehicles inside the game use stylized/fictional markings where appropriate (e.g., `QAZAQ FUEL`, `ДҮКЕН 24/7`, `KZ MOTORS`) and do not redistribute copyrighted brand logos.

## Procedural HD Asset Pack (`tools/generate_kz_assets.py` / `tools/gen_assets_native.c`)
- All bundled PNG topographic/relief maps, 2K/4K seamless PBR terrain/architecture textures, mission/region landscape plates, custom `boot_splash.png`, and 48 kHz stereo PCM audio loops/SFX are deterministically generated specifically for KZ Drive 3D under the repository license (no copyrighted third-party media).
