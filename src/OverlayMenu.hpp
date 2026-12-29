#pragma once

namespace ff {

class OverlayMenu {
public:
    static OverlayMenu& Instance();

    void Start();
    void Stop();

private:
    OverlayMenu() = default;
    bool started_ = false;
};

} // namespace ff
