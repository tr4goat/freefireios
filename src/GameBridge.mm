#include "GameBridge.hpp"

#include <chrono>
#include <limits>

namespace ff {

namespace {

uint64_t NowMs() {
    using namespace std::chrono;
    return static_cast<uint64_t>(duration_cast<milliseconds>(steady_clock::now().time_since_epoch()).count());
}

template <typename T>
bool UnboxValue(Il2CppObject* boxed, T& out) {
    if (!boxed) return false;
    void* raw = Il2CppResolver::Instance().object_unbox(boxed);
    if (!raw) return false;
    out = *reinterpret_cast<const T*>(raw);
    return true;
}

} // namespace

GameBridge& GameBridge::Instance() {
    static GameBridge inst;
    return inst;
}

bool GameBridge::EnsureSymbols() {
    if (symbolsResolved_) return true;

    auto& il2cpp = Il2CppResolver::Instance();
    if (!il2cpp.Initialize()) return false;

    cameraClass_ = il2cpp.GetClass(Symbols::kUnityAssembly, Symbols::kUnityNs, Symbols::kCameraClass);
    componentClass_ = il2cpp.GetClass(Symbols::kUnityAssembly, Symbols::kUnityNs, Symbols::kComponentClass);
    transformClass_ = il2cpp.GetClass(Symbols::kUnityAssembly, Symbols::kUnityNs, Symbols::kTransformClass);
    objectClass_ = il2cpp.GetClass(Symbols::kUnityAssembly, Symbols::kUnityNs, Symbols::kObjectClass);
    screenClass_ = il2cpp.GetClass(Symbols::kUnityAssembly, Symbols::kUnityNs, Symbols::kScreenClass);
    playerClass_ = il2cpp.GetClass(Symbols::kGameAssembly, Symbols::kCowPlayNs, Symbols::kPlayerClass);

    if (!cameraClass_ || !componentClass_ || !transformClass_ || !objectClass_ || !screenClass_ || !playerClass_) {
        return false;
    }

    cameraGetMain_ = il2cpp.GetMethod(cameraClass_, "get_main", 0);
    cameraWorldToScreen_ = il2cpp.GetMethod(cameraClass_, "WorldToScreenPoint", 1);
    componentGetTransform_ = il2cpp.GetMethod(componentClass_, "get_transform", 0);
    transformGetPos_ = il2cpp.GetMethod(transformClass_, "get_position", 0);
    objectFindObjects_ = il2cpp.GetMethod(objectClass_, "FindObjectsOfType", 1);
    screenGetWidth_ = il2cpp.GetMethod(screenClass_, "get_width", 0);
    screenGetHeight_ = il2cpp.GetMethod(screenClass_, "get_height", 0);

    playerTypeObj_ = il2cpp.GetTypeObject(playerClass_);
    playerIsLocal_ = il2cpp.GetMethod(playerClass_, Symbols::kIsLocalPlayer, 0);
    playerIsTeammate_ = il2cpp.GetMethod(playerClass_, Symbols::kIsLocalTeammate, 0);
    playerIsDieing_ = il2cpp.GetMethod(playerClass_, Symbols::kIsDieing, 0);
    playerGetCurHP_ = il2cpp.GetMethod(playerClass_, Symbols::kGetCurHP, 0);
    playerGetMaxHP_ = il2cpp.GetMethod(playerClass_, Symbols::kGetMaxHP, 0);
    playerGetNickName_ = il2cpp.GetMethod(playerClass_, Symbols::kGetNickName, 0);
    playerGetTeamIndex_ = il2cpp.GetMethod(playerClass_, Symbols::kGetTeamIndex, 0);
    playerGetHeadTF_ = il2cpp.GetMethod(playerClass_, Symbols::kGetHeadTF, 0);
    playerGetRootTF_ = il2cpp.GetMethod(playerClass_, Symbols::kGetRootTF, 0);
    playerGetSpineTF_ = il2cpp.GetMethod(playerClass_, Symbols::kGetSpineTF, 0);
    playerGetHipsTF_ = il2cpp.GetMethod(playerClass_, Symbols::kGetHipsTF, 0);
    playerGetAimRot_ = il2cpp.GetMethod(playerClass_, Symbols::kGetAimRotation, 0);
    playerSetAimRot_ = il2cpp.GetMethod(playerClass_, Symbols::kSetAimRotation, 1);
    playerIsFiring_ = il2cpp.GetMethod(playerClass_, Symbols::kIsFiring, 0);
    playerGetSighting_ = il2cpp.GetMethod(playerClass_, Symbols::kGetSightingState, 0);
    playerIsClientBot_ = il2cpp.GetField(playerClass_, Symbols::kIsClientBotField);

    if (!cameraGetMain_ || !cameraWorldToScreen_ || !transformGetPos_ ||
        !objectFindObjects_ || !playerTypeObj_ || !playerIsLocal_) {
        return false;
    }

    symbolsResolved_ = true;
    return true;
}

Vec3 GameBridge::GetTransformPosition(Il2CppObject* transform) {
    if (!transform || !transformGetPos_) return {};
    Il2CppObject* boxed = Il2CppResolver::Instance().Invoke(transformGetPos_, transform, nullptr);
    Vec3 pos{};
    if (!UnboxValue(boxed, pos) || !pos.IsPlausibleWorldPos()) return {};
    return pos;
}

bool GameBridge::WorldToScreen(Il2CppObject* camera, const Vec3& world, Vec3& outUnityScreen) {
    if (!camera || !cameraWorldToScreen_ || !world.IsPlausibleWorldPos()) return false;
    Vec3 pt = world;
    void* args[1] = {&pt};
    Il2CppObject* boxed = Il2CppResolver::Instance().Invoke(cameraWorldToScreen_, camera, args);
    return UnboxValue(boxed, outUnityScreen) && outUnityScreen.IsFinite();
}

void GameBridge::Update(float uiWidth, float uiHeight, GameSnapshot& outSnapshot) {
    outSnapshot = GameSnapshot{};

    bool ready = EnsureSymbols();
    outSnapshot.symbols.il2cppApi = Il2CppResolver::Instance().IsReady();
    outSnapshot.symbols.camera = (cameraGetMain_ != nullptr && cameraWorldToScreen_ != nullptr);
    outSnapshot.symbols.transform = (transformGetPos_ != nullptr);
    outSnapshot.symbols.findObjects = (objectFindObjects_ != nullptr);
    outSnapshot.symbols.playerClass = (playerClass_ != nullptr && playerIsLocal_ != nullptr);
    outSnapshot.symbols.headTF = (playerGetHeadTF_ != nullptr);
    outSnapshot.symbols.curHP = (playerGetCurHP_ != nullptr);
    outSnapshot.symbols.aimRot = (playerGetAimRot_ != nullptr && playerSetAimRot_ != nullptr);
    outSnapshot.symbols.firing = (playerIsFiring_ != nullptr);
    outSnapshot.symbols.sighting = (playerGetSighting_ != nullptr);

    if (!ready) {
        return;
    }
    outSnapshot.il2cppReady = true;

    auto& il2cpp = Il2CppResolver::Instance();
    il2cpp.EnsureThreadAttached();

    Il2CppObject* mainCam = il2cpp.Invoke(cameraGetMain_, nullptr, nullptr);
    if (!mainCam) {
        cachedPlayers_.clear();
        return;
    }

    int32_t sw = 0, sh = 0;
    if (screenGetWidth_ && screenGetHeight_) {
        UnboxValue(il2cpp.Invoke(screenGetWidth_, nullptr, nullptr), sw);
        UnboxValue(il2cpp.Invoke(screenGetHeight_, nullptr, nullptr), sh);
    }
    outSnapshot.unityWidth = (sw > 100) ? static_cast<float>(sw) : uiWidth;
    outSnapshot.unityHeight = (sh > 100) ? static_cast<float>(sh) : uiHeight;

    uint64_t now = NowMs();
    if (now - lastScanMs_ > 250 || cachedPlayers_.empty()) {
        lastScanMs_ = now;
        cachedPlayers_.clear();
        void* args[1] = {playerTypeObj_};
        auto* arr = reinterpret_cast<Il2CppArray*>(il2cpp.Invoke(objectFindObjects_, nullptr, args));
        size_t len = il2cpp.GetArrayLength(arr);
        constexpr size_t kMaxPlayers = 64;
        if (len > kMaxPlayers) len = kMaxPlayers;
        for (size_t i = 0; i < len; ++i) {
            if (Il2CppObject* obj = il2cpp.GetArrayElement(arr, i)) {
                cachedPlayers_.push_back(obj);
            }
        }
    }

    Il2CppObject* localPlayer = nullptr;
    Vec3 localPos{};

    for (Il2CppObject* p : cachedPlayers_) {
        if (!p) continue;
        bool isLocal = false;
        if (UnboxValue(il2cpp.Invoke(playerIsLocal_, p, nullptr), isLocal) && isLocal) {
            localPlayer = p;
            if (playerGetRootTF_) {
                auto* tf = il2cpp.Invoke(playerGetRootTF_, p, nullptr);
                localPos = GetTransformPosition(tf);
            }
            break;
        }
    }

    if (!localPlayer) {
        return;
    }
    outSnapshot.inMatch = true;

    Il2CppObject* camTF = componentGetTransform_ ? il2cpp.Invoke(componentGetTransform_, mainCam, nullptr) : nullptr;
    Vec3 camPos = GetTransformPosition(camTF);
    if (!localPos.IsPlausibleWorldPos() || localPos.LengthSq() < 1e-4f) {
        localPos = camPos;
    }

    const Vec2 screenCenter{uiWidth * 0.5f, uiHeight * 0.5f};
    const PlayerSnapshot* bestTarget = nullptr;
    float bestFovDist = std::numeric_limits<float>::max();

    for (Il2CppObject* p : cachedPlayers_) {
        if (!p || p == localPlayer) continue;

        int32_t hp = 0;
        if (playerGetCurHP_) {
            if (!UnboxValue(il2cpp.Invoke(playerGetCurHP_, p, nullptr), hp) || hp <= 0) {
                continue;
            }
        }

        int32_t maxHp = 200;
        if (playerGetMaxHP_) {
            UnboxValue(il2cpp.Invoke(playerGetMaxHP_, p, nullptr), maxHp);
            if (maxHp <= 0) maxHp = 200;
        }

        bool isTeammate = false;
        if (playerIsTeammate_) {
            UnboxValue(il2cpp.Invoke(playerIsTeammate_, p, nullptr), isTeammate);
        }

        bool isKnocked = false;
        if (playerIsDieing_) {
            UnboxValue(il2cpp.Invoke(playerIsDieing_, p, nullptr), isKnocked);
        }

        Il2CppObject* headTF = playerGetHeadTF_ ? il2cpp.Invoke(playerGetHeadTF_, p, nullptr) : nullptr;
        Il2CppObject* rootTF = playerGetRootTF_ ? il2cpp.Invoke(playerGetRootTF_, p, nullptr) : nullptr;
        Vec3 headW = GetTransformPosition(headTF);
        Vec3 rootW = GetTransformPosition(rootTF);
        if (!rootW.IsPlausibleWorldPos() || rootW.LengthSq() < 1e-4f) continue;
        if (!headW.IsPlausibleWorldPos() || headW.LengthSq() < 1e-4f) {
            headW = rootW + Vec3{0.0f, 1.65f, 0.0f};
        }

        float dist = localPos.DistanceTo(rootW);
        if (dist > g_Settings.espMaxDistance && !g_Settings.aimbotEnabled) {
            continue;
        }

        PlayerSnapshot entry;
        entry.ptr = reinterpret_cast<uintptr_t>(p);
        entry.curHP = hp;
        entry.maxHP = maxHp;
        entry.isTeammate = isTeammate;
        entry.isKnocked = isKnocked;
        entry.distance = dist;
        entry.headWorld = headW;
        entry.rootWorld = rootW;

        // Resolve aim bone
        entry.aimBoneWorld = headW;
        if (g_Settings.aimBone == AimBone::Spine && playerGetSpineTF_) {
            Vec3 spineW = GetTransformPosition(il2cpp.Invoke(playerGetSpineTF_, p, nullptr));
            if (spineW.LengthSq() > 1e-4f) entry.aimBoneWorld = spineW;
        } else if (g_Settings.aimBone == AimBone::Hips && playerGetHipsTF_) {
            Vec3 hipsW = GetTransformPosition(il2cpp.Invoke(playerGetHipsTF_, p, nullptr));
            if (hipsW.LengthSq() > 1e-4f) entry.aimBoneWorld = hipsW;
        }

        if (playerGetTeamIndex_) {
            UnboxValue(il2cpp.Invoke(playerGetTeamIndex_, p, nullptr), entry.teamIndex);
        }
        if (playerIsClientBot_) {
            il2cpp.GetFieldValue(p, playerIsClientBot_, &entry.isBot);
        }
        if (playerGetNickName_) {
            auto* strObj = reinterpret_cast<Il2CppString*>(il2cpp.Invoke(playerGetNickName_, p, nullptr));
            entry.name = il2cpp.ReadString(strObj);
        }
        if (entry.name.empty()) {
            entry.name = entry.isBot ? "Bot" : "Player";
        }

        Vec3 unityHead{}, unityRoot{};
        Vec2 uiHead{}, uiRoot{};
        if (WorldToScreen(mainCam, headW + Vec3{0.0f, 0.18f, 0.0f}, unityHead) &&
            WorldToScreen(mainCam, rootW, unityRoot) &&
            UnityScreenToUI(unityHead, outSnapshot.unityWidth, outSnapshot.unityHeight, uiWidth, uiHeight, uiHead) &&
            UnityScreenToUI(unityRoot, outSnapshot.unityWidth, outSnapshot.unityHeight, uiWidth, uiHeight, uiRoot)) {
            entry.headScreen = uiHead;
            entry.rootScreen = uiRoot;
            float h = std::fabs(uiRoot.y - uiHead.y);
            if (h > 4.0f && h < uiHeight * 2.0f) {
                entry.onScreen = true;
                entry.boxH = h;
                entry.boxW = h * 0.48f;
                entry.boxX = uiHead.x - entry.boxW * 0.5f;
                entry.boxY = uiHead.y;
            }
        }

        outSnapshot.enemies.push_back(std::move(entry));
        const PlayerSnapshot& ref = outSnapshot.enemies.back();

        if (g_Settings.aimbotEnabled && ref.onScreen) {
            if (g_Settings.aimIgnoreTeam && ref.isTeammate) continue;
            if (g_Settings.aimIgnoreKnocked && ref.isKnocked) continue;
            float fovDist = ref.headScreen.DistanceTo(screenCenter);
            if (fovDist <= g_Settings.aimFovPixels && fovDist < bestFovDist) {
                bestFovDist = fovDist;
                bestTarget = &ref;
            }
        }
    }

    // Aimbot execution
    if (g_Settings.aimbotEnabled && bestTarget && playerSetAimRot_ && camPos.LengthSq() > 1e-4f) {
        bool triggerActive = (g_Settings.aimTrigger == AimTrigger::Always);
        if (g_Settings.aimTrigger == AimTrigger::WhenFiring && playerIsFiring_) {
            UnboxValue(il2cpp.Invoke(playerIsFiring_, localPlayer, nullptr), triggerActive);
        } else if (g_Settings.aimTrigger == AimTrigger::WhenSighting && playerGetSighting_) {
            int32_t sightState = 0;
            if (UnboxValue(il2cpp.Invoke(playerGetSighting_, localPlayer, nullptr), sightState)) {
                triggerActive = (sightState != 0);
            }
        }

        if (triggerActive) {
            Vec3 dir = bestTarget->aimBoneWorld - camPos;
            Quat desired = LookRotationLH(dir);
            Quat finalRot = desired;

            if (playerGetAimRot_ && g_Settings.aimSmooth < 0.99f) {
                Quat current{};
                if (UnboxValue(il2cpp.Invoke(playerGetAimRot_, localPlayer, nullptr), current) && current.IsFinite()) {
                    finalRot = SlerpQuat(current, desired, g_Settings.aimSmooth);
                }
            }

            if (finalRot.IsFinite()) {
                void* args[1] = {&finalRot};
                il2cpp.Invoke(playerSetAimRot_, localPlayer, args);
            }
        }
    }
}

} // namespace ff
