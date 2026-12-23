# Архитектура KZ Drive 3D

## Слои системы
1. **Нативное ядро симуляции (`native/kz_core`, C++17)**
   - Не зависит от графического движка. Собирается через CMake на Linux/Windows и через Android NDK (`arm64-v8a`) в `libkz_core.so`.
   - `SergekSystem` — расчёт штрафов по категориям КоАП РК (+10..20 / +20..40 / +40+ км/ч → 5 / 10 / 20 МРП), допуск 10 км/ч, антирадар, 50% скидка ЦОН, триггер полиции.
   - `VehiclePhysics` — продольное/боковое сцепление шин (дрифт), передаточные числа (1–6), RPM, турбо/нитро, наклон кузова, AABB-коллизии со зданиями.
   - `ArenaEngine` — круговой режим выживания с комбо-бонусами, вращающимися ловушками и таймером.
   - `EconomyMissionSystem` — машина состояний сюжетной линии и баланса в тенге (₸).
   - `c_api.cpp` — чистый C ABI для безопасного вызова из Android NDK / Godot GDExtension.

2. **Мост GDExtension (`gdextension/`, C++)**
   - Связывает `libkz_core` с Godot 4.3 через `KzBridgeNode` и `SCons`.

3. **Игровой движок (`godot_project/`, Godot 4.3)**
   - Рендер `GL Compatibility` для максимальной стабильности на всех Android GPU (Adreno, Mali, PowerVR) с `ACES Filmic`, `Glow`, `Fog`, `DirectionalLight3D` и тенями.
   - Текстуры и компрессия: `ETC2/ASTC` включён в `project.godot`.
   - Шейдеры написаны на **Godot Shading Language (GLSL)**.
   - Скрипты разделены по зонам ответственности: `game_state.gd`, `main_world.gd`, `player_car.gd`, `npc_manager.gd`, `sergek_manager.gd`, `arena_manager.gd`, `hud_controller.gd`.

4. **CI/CD (`.github/workflows/build-android.yml`)**
   - `cpp-native-and-ndk`: C++17 сборка + `ctest` + кросс-компиляция Android NDK `arm64-v8a`.
   - `build-android-apk`: экспорт подписанного `KZ-Drive-3D-debug.apk` на Godot 4.3 и публикация в **GitHub Releases**.
