#pragma once

#include <cstdint>

namespace ff {

// Verified against Info.plist and global-metadata.dat from:
// C:\Users\7\Downloads\freefire (2)\Payload\FreeFire.app
struct BuildTarget {
    static constexpr const char* kBundleId = "com.dts.freefireth";
    static constexpr const char* kVersion = "1.135.1";
    static constexpr const char* kBuild = "2019121487";
    static constexpr int32_t kMetadataVersion = 31;
};

// Verified IL2CPP class, method, and field names from global-metadata.dat (1.135.1 / 2019121487).
// Offsets are resolved dynamically at runtime via il2cpp_* APIs in UnityFramework.
struct Symbols {
    // UnityEngine.CoreModule
    static constexpr const char* kUnityAssembly = "UnityEngine.CoreModule";
    static constexpr const char* kUnityNs = "UnityEngine";
    static constexpr const char* kCameraClass = "Camera";
    static constexpr const char* kTransformClass = "Transform";
    static constexpr const char* kComponentClass = "Component";
    static constexpr const char* kObjectClass = "Object";
    static constexpr const char* kScreenClass = "Screen";

    // Free Fire (Assembly-CSharp)
    static constexpr const char* kGameAssembly = "Assembly-CSharp";
    static constexpr const char* kCowPlayNs = "COW.GamePlay";
    static constexpr const char* kPlayerClass = "Player";
    static constexpr const char* kAttackableEntityClass = "AttackableEntity";

    // Verified COW.GamePlay.Player methods
    static constexpr const char* kIsLocalPlayer = "IsLocalPlayer";
    static constexpr const char* kIsLocalTeammate = "IsLocalTeammate";
    static constexpr const char* kIsDieing = "get_IsDieing";
    static constexpr const char* kGetCurHP = "get_CurHP";
    static constexpr const char* kGetMaxHP = "get_MaxHP";
    static constexpr const char* kGetNickName = "get_NickName";
    static constexpr const char* kGetTeamIndex = "get_TeamIndex";
    static constexpr const char* kGetHeadTF = "GetHeadTF";
    static constexpr const char* kGetRootTF = "get_RootTransform";
    static constexpr const char* kGetSpineTF = "get_SpineBoneTransform";
    static constexpr const char* kGetHipsTF = "get_HipsBoneTransform";
    static constexpr const char* kGetAimRotation = "GetAimRotation";
    static constexpr const char* kSetAimRotation = "SetAimRotation";
    static constexpr const char* kIsFiring = "IsFiring";
    static constexpr const char* kGetSightingState = "GetSightingState";

    // Verified COW.GamePlay.Player fields
    static constexpr const char* kIsClientBotField = "IsClientBot";
};

enum class AimBone : int {
    Head = 0,
    Spine = 1,
    Hips = 2
};

enum class AimTrigger : int {
    Always = 0,
    WhenFiring = 1,
    WhenSighting = 2
};

struct MenuSettings {
    bool menuOpen = true;

    // ESP
    bool espEnabled = true;
    bool espBox = true;
    bool espCornerBox = true;
    bool espSnapline = false;
    bool espHealthBar = true;
    bool espName = true;
    bool espDistance = true;
    bool espHeadDot = true;
    bool espIgnoreTeam = true;
    bool espIgnoreKnocked = false;
    float espMaxDistance = 250.0f;

    // Aimbot (uncalibrated smoothing defaults; tune in-game)
    bool aimbotEnabled = false;
    bool aimShowFov = true;
    float aimFovPixels = 120.0f;
    float aimSmooth = 0.25f; // 0.05 (slow) .. 1.0 (instant)
    AimBone aimBone = AimBone::Head;
    AimTrigger aimTrigger = AimTrigger::WhenFiring;
    bool aimIgnoreTeam = true;
    bool aimIgnoreKnocked = true;
};

inline MenuSettings g_Settings;

} // namespace ff
