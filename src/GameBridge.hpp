#pragma once

#include "Config.hpp"
#include "Il2CppResolver.hpp"
#include "Math.hpp"

#include <cstdint>
#include <string>
#include <vector>

namespace ff {

struct PlayerSnapshot {
    uintptr_t ptr = 0;
    std::string name;
    int32_t curHP = 0;
    int32_t maxHP = 0;
    int32_t teamIndex = -1;
    bool isTeammate = false;
    bool isKnocked = false;
    bool isBot = false;
    float distance = 0.0f;

    Vec3 headWorld{};
    Vec3 aimBoneWorld{};
    Vec3 rootWorld{};

    Vec2 headScreen{};
    Vec2 rootScreen{};
    bool onScreen = false;
    float boxX = 0.0f;
    float boxY = 0.0f;
    float boxW = 0.0f;
    float boxH = 0.0f;
};

struct SymbolStatus {
    bool il2cppApi = false;
    bool camera = false;
    bool transform = false;
    bool findObjects = false;
    bool playerClass = false;
    bool headTF = false;
    bool curHP = false;
    bool aimRot = false;
    bool firing = false;
    bool sighting = false;
};

struct GameSnapshot {
    bool il2cppReady = false;
    bool inMatch = false;
    SymbolStatus symbols{};
    float unityWidth = 0.0f;
    float unityHeight = 0.0f;
    std::vector<PlayerSnapshot> enemies;
};

class GameBridge {
public:
    static GameBridge& Instance();

    void Update(float uiWidth, float uiHeight, GameSnapshot& outSnapshot);

private:
    GameBridge() = default;

    bool EnsureSymbols();
    Vec3 GetTransformPosition(Il2CppObject* transform);
    bool WorldToScreen(Il2CppObject* camera, const Vec3& world, Vec3& outUnityScreen);

    bool symbolsResolved_ = false;
    uint64_t lastScanMs_ = 0;
    std::vector<Il2CppObject*> cachedPlayers_;

    // UnityEngine classes & methods
    Il2CppClass* cameraClass_ = nullptr;
    const MethodInfo* cameraGetMain_ = nullptr;
    const MethodInfo* cameraWorldToScreen_ = nullptr;

    Il2CppClass* componentClass_ = nullptr;
    const MethodInfo* componentGetTransform_ = nullptr;

    Il2CppClass* transformClass_ = nullptr;
    const MethodInfo* transformGetPos_ = nullptr;

    Il2CppClass* objectClass_ = nullptr;
    const MethodInfo* objectFindObjects_ = nullptr;

    Il2CppClass* screenClass_ = nullptr;
    const MethodInfo* screenGetWidth_ = nullptr;
    const MethodInfo* screenGetHeight_ = nullptr;

    // COW.GamePlay.Player class, methods, fields
    Il2CppClass* playerClass_ = nullptr;
    Il2CppObject* playerTypeObj_ = nullptr;

    const MethodInfo* playerIsLocal_ = nullptr;
    const MethodInfo* playerIsTeammate_ = nullptr;
    const MethodInfo* playerIsDieing_ = nullptr;
    const MethodInfo* playerGetCurHP_ = nullptr;
    const MethodInfo* playerGetMaxHP_ = nullptr;
    const MethodInfo* playerGetNickName_ = nullptr;
    const MethodInfo* playerGetTeamIndex_ = nullptr;
    const MethodInfo* playerGetHeadTF_ = nullptr;
    const MethodInfo* playerGetRootTF_ = nullptr;
    const MethodInfo* playerGetSpineTF_ = nullptr;
    const MethodInfo* playerGetHipsTF_ = nullptr;
    const MethodInfo* playerGetAimRot_ = nullptr;
    const MethodInfo* playerSetAimRot_ = nullptr;
    const MethodInfo* playerIsFiring_ = nullptr;
    const MethodInfo* playerGetSighting_ = nullptr;
    FieldInfo* playerIsClientBot_ = nullptr;
};

} // namespace ff
