#pragma once

#include <algorithm>
#include <cmath>
#include <cstdint>

namespace ff {

struct Vec2 {
    float x = 0.0f;
    float y = 0.0f;

    bool IsFinite() const {
        return std::isfinite(x) && std::isfinite(y);
    }

    float DistanceTo(const Vec2& other) const {
        float dx = x - other.x;
        float dy = y - other.y;
        return std::sqrt(dx * dx + dy * dy);
    }
};

struct Vec3 {
    float x = 0.0f;
    float y = 0.0f;
    float z = 0.0f;

    Vec3 operator+(const Vec3& o) const { return {x + o.x, y + o.y, z + o.z}; }
    Vec3 operator-(const Vec3& o) const { return {x - o.x, y - o.y, z - o.z}; }
    Vec3 operator*(float s) const { return {x * s, y * s, z * s}; }

    bool IsFinite() const {
        return std::isfinite(x) && std::isfinite(y) && std::isfinite(z);
    }

    float LengthSq() const {
        return x * x + y * y + z * z;
    }

    float Length() const {
        return std::sqrt(LengthSq());
    }

    float DistanceTo(const Vec3& o) const {
        return (*this - o).Length();
    }

    bool IsPlausibleWorldPos() const {
        if (!IsFinite()) return false;
        constexpr float kMaxCoord = 50000.0f;
        return std::fabs(x) < kMaxCoord && std::fabs(y) < kMaxCoord && std::fabs(z) < kMaxCoord;
    }
};

// Unity left-handed, Y-up quaternion (x, y, z, w)
struct Quat {
    float x = 0.0f;
    float y = 0.0f;
    float z = 0.0f;
    float w = 1.0f;

    bool IsFinite() const {
        return std::isfinite(x) && std::isfinite(y) && std::isfinite(z) && std::isfinite(w);
    }

    Quat Normalized() const {
        float n = std::sqrt(x * x + y * y + z * z + w * w);
        if (n < 1e-6f || !std::isfinite(n)) return {0.0f, 0.0f, 0.0f, 1.0f};
        float inv = 1.0f / n;
        return {x * inv, y * inv, z * inv, w * inv};
    }
};

// Computes Unity LookRotation(forward, Vector3.up) for left-handed Y-up coordinates.
inline Quat LookRotationLH(const Vec3& dir) {
    float len = dir.Length();
    if (len < 1e-5f || !std::isfinite(len)) {
        return {0.0f, 0.0f, 0.0f, 1.0f};
    }
    Vec3 f = dir * (1.0f / len);

    // Cross(up(0,1,0), f) = (f.z, 0, -f.x)
    Vec3 r = {f.z, 0.0f, -f.x};
    float rLen = r.Length();
    if (rLen < 1e-5f) {
        r = {1.0f, 0.0f, 0.0f};
    } else {
        r = r * (1.0f / rLen);
    }

    // u = Cross(f, r)
    Vec3 u = {
        f.y * r.z - f.z * r.y,
        f.z * r.x - f.x * r.z,
        f.x * r.y - f.y * r.x
    };

    float m00 = r.x, m01 = u.x, m02 = f.x;
    float m10 = r.y, m11 = u.y, m12 = f.y;
    float m20 = r.z, m21 = u.z, m22 = f.z;

    float trace = m00 + m11 + m22;
    Quat q;
    if (trace > 0.0f) {
        float s = std::sqrt(trace + 1.0f) * 2.0f;
        q.w = 0.25f * s;
        q.x = (m21 - m12) / s;
        q.y = (m02 - m20) / s;
        q.z = (m10 - m01) / s;
    } else if (m00 > m11 && m00 > m22) {
        float s = std::sqrt(1.0f + m00 - m11 - m22) * 2.0f;
        q.w = (m21 - m12) / s;
        q.x = 0.25f * s;
        q.y = (m01 + m10) / s;
        q.z = (m02 + m20) / s;
    } else if (m11 > m22) {
        float s = std::sqrt(1.0f + m11 - m00 - m22) * 2.0f;
        q.w = (m02 - m20) / s;
        q.x = (m01 + m10) / s;
        q.y = 0.25f * s;
        q.z = (m12 + m21) / s;
    } else {
        float s = std::sqrt(1.0f + m22 - m00 - m11) * 2.0f;
        q.w = (m10 - m01) / s;
        q.x = (m02 + m20) / s;
        q.y = (m12 + m21) / s;
        q.z = 0.25f * s;
    }
    return q.Normalized();
}

// Shortest-path spherical linear interpolation between two unit quaternions.
inline Quat SlerpQuat(Quat a, Quat b, float t) {
    t = std::clamp(t, 0.0f, 1.0f);
    a = a.Normalized();
    b = b.Normalized();

    float dot = a.x * b.x + a.y * b.y + a.z * b.z + a.w * b.w;
    if (dot < 0.0f) {
        b = {-b.x, -b.y, -b.z, -b.w};
        dot = -dot;
    }

    if (dot > 0.9995f) {
        Quat res = {
            a.x + t * (b.x - a.x),
            a.y + t * (b.y - a.y),
            a.z + t * (b.z - a.z),
            a.w + t * (b.w - a.w)
        };
        return res.Normalized();
    }

    float theta0 = std::acos(std::clamp(dot, -1.0f, 1.0f));
    float theta = theta0 * t;
    float sinTheta = std::sin(theta);
    float sinTheta0 = std::sin(theta0);
    if (std::fabs(sinTheta0) < 1e-6f) return a;

    float s0 = std::cos(theta) - dot * sinTheta / sinTheta0;
    float s1 = sinTheta / sinTheta0;
    return Quat{
        s0 * a.x + s1 * b.x,
        s0 * a.y + s1 * b.y,
        s0 * a.z + s1 * b.z,
        s0 * a.w + s1 * b.w
    }.Normalized();
}

// Converts Unity WorldToScreenPoint output (origin bottom-left, pixels) to UI/ImGui (origin top-left, points).
inline bool UnityScreenToUI(const Vec3& unityScreenPt, float unityWidth, float unityHeight,
                            float uiWidth, float uiHeight, Vec2& outUI) {
    if (!unityScreenPt.IsFinite() || unityScreenPt.z <= 0.05f) {
        return false;
    }
    if (unityWidth <= 1.0f || unityHeight <= 1.0f || uiWidth <= 1.0f || uiHeight <= 1.0f) {
        return false;
    }
    float nx = unityScreenPt.x / unityWidth;
    float ny = 1.0f - (unityScreenPt.y / unityHeight);
    outUI.x = nx * uiWidth;
    outUI.y = ny * uiHeight;
    return outUI.IsFinite();
}

} // namespace ff
