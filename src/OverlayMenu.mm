#import "OverlayMenu.hpp"
#import "Config.hpp"
#import "GameBridge.hpp"

#import <Metal/Metal.h>
#import <MetalKit/MetalKit.h>
#import <UIKit/UIKit.h>

#include "imgui.h"
#include "imgui_impl_metal.h"

#include <algorithm>
#include <cstdio>

@interface FFOverlayViewController : UIViewController <MTKViewDelegate>
@property (nonatomic, strong) MTKView* mtkView;
@property (nonatomic, strong) id<MTLCommandQueue> commandQueue;
@property (nonatomic, assign) CGRect menuRect;
@property (nonatomic, assign) CGRect toggleRect;
@property (nonatomic, assign) BOOL draggingToggle;
@property (nonatomic, assign) CGPoint dragStartTouch;
@property (nonatomic, assign) CGPoint dragStartOrigin;
@end

@interface FFPassThroughWindow : UIWindow
@property (nonatomic, weak) FFOverlayViewController* overlayVC;
@end

@implementation FFPassThroughWindow

- (UIView*)hitTest:(CGPoint)point withEvent:(UIEvent*)event {
    UIView* hit = [super hitTest:point withEvent:event];
    if (!self.overlayVC) return nil;

    if (CGRectContainsPoint(self.overlayVC.toggleRect, point)) {
        return hit;
    }
    if (ff::g_Settings.menuOpen && CGRectContainsPoint(self.overlayVC.menuRect, point)) {
        return hit;
    }
    return nil;
}

@end

@implementation FFOverlayViewController

- (void)viewDidLoad {
    [super viewDidLoad];

    self.view.backgroundColor = [UIColor clearColor];
    self.view.opaque = NO;

    id<MTLDevice> device = MTLCreateSystemDefaultDevice();
    if (!device) return;

    self.commandQueue = [device newCommandQueue];
    self.mtkView = [[MTKView alloc] initWithFrame:self.view.bounds device:device];
    self.mtkView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.mtkView.backgroundColor = [UIColor clearColor];
    self.mtkView.opaque = NO;
    self.mtkView.clearColor = MTLClearColorMake(0.0, 0.0, 0.0, 0.0);
    self.mtkView.preferredFramesPerSecond = 60;
    self.mtkView.delegate = self;
    self.mtkView.userInteractionEnabled = YES;
    [self.view addSubview:self.mtkView];

    self.toggleRect = CGRectMake(24.0, 64.0, 46.0, 46.0);
    self.menuRect = CGRectMake(80.0, 64.0, 340.0, 320.0);

    IMGUI_CHECKVERSION();
    ImGui::CreateContext();
    ImGuiIO& io = ImGui::GetIO();
    io.IniFilename = nullptr;
    io.ConfigFlags |= ImGuiConfigFlags_IsTouchScreen;

    ImGui::StyleColorsDark();
    ImGuiStyle& style = ImGui::GetStyle();
    style.WindowRounding = 8.0f;
    style.FrameRounding = 5.0f;
    style.GrabRounding = 4.0f;
    style.Colors[ImGuiCol_WindowBg] = ImVec4(0.08f, 0.09f, 0.12f, 0.90f);
    style.Colors[ImGuiCol_TitleBgActive] = ImVec4(0.14f, 0.36f, 0.68f, 0.95f);

    ImGui_ImplMetal_Init(device);
}

- (void)dealloc {
    if (ImGui::GetCurrentContext()) {
        ImGui_ImplMetal_Shutdown();
        ImGui::DestroyContext();
    }
}

- (void)mtkView:(MTKView*)view drawableSizeWillChange:(CGSize)size {
    (void)view;
    (void)size;
}

- (void)updateTouchPoint:(UITouch*)touch pressed:(BOOL)pressed {
    if (!ImGui::GetCurrentContext()) return;
    CGPoint pt = [touch locationInView:self.mtkView];
    ImGuiIO& io = ImGui::GetIO();
    io.AddMousePosEvent(static_cast<float>(pt.x), static_cast<float>(pt.y));
    io.AddMouseButtonEvent(0, pressed);
}

- (void)touchesBegan:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)event {
    (void)event;
    UITouch* touch = [touches anyObject];
    if (!touch) return;
    CGPoint pt = [touch locationInView:self.mtkView];

    if (CGRectContainsPoint(self.toggleRect, pt)) {
        self.draggingToggle = YES;
        self.dragStartTouch = pt;
        self.dragStartOrigin = self.toggleRect.origin;
        return;
    }
    [self updateTouchPoint:touch pressed:YES];
}

- (void)touchesMoved:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)event {
    (void)event;
    UITouch* touch = [touches anyObject];
    if (!touch) return;
    CGPoint pt = [touch locationInView:self.mtkView];

    if (self.draggingToggle) {
        CGFloat dx = pt.x - self.dragStartTouch.x;
        CGFloat dy = pt.y - self.dragStartTouch.y;
        CGRect r = self.toggleRect;
        r.origin.x = std::clamp(self.dragStartOrigin.x + dx, 8.0, self.view.bounds.size.width - r.size.width - 8.0);
        r.origin.y = std::clamp(self.dragStartOrigin.y + dy, 8.0, self.view.bounds.size.height - r.size.height - 8.0);
        self.toggleRect = r;
        return;
    }
    [self updateTouchPoint:touch pressed:YES];
}

- (void)touchesEnded:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)event {
    (void)event;
    UITouch* touch = [touches anyObject];
    if (!touch) return;
    CGPoint pt = [touch locationInView:self.mtkView];

    if (self.draggingToggle) {
        self.draggingToggle = NO;
        CGFloat moved = hypot(pt.x - self.dragStartTouch.x, pt.y - self.dragStartTouch.y);
        if (moved < 8.0) {
            ff::g_Settings.menuOpen = !ff::g_Settings.menuOpen;
        }
        return;
    }
    [self updateTouchPoint:touch pressed:NO];
}

- (void)touchesCancelled:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)event {
    (void)event;
    self.draggingToggle = NO;
    UITouch* touch = [touches anyObject];
    if (touch) {
        [self updateTouchPoint:touch pressed:NO];
    }
}

- (void)drawESP:(const ff::GameSnapshot&)snap uiSize:(CGSize)uiSize {
    ImDrawList* dl = ImGui::GetBackgroundDrawList();
    if (!dl) return;

    if (ff::g_Settings.aimbotEnabled && ff::g_Settings.aimShowFov && snap.inMatch) {
        dl->AddCircle(
            ImVec2(static_cast<float>(uiSize.width * 0.5), static_cast<float>(uiSize.height * 0.5)),
            ff::g_Settings.aimFovPixels,
            IM_COL32(255, 255, 255, 160),
            48,
            1.5f);
    }

    if (!ff::g_Settings.espEnabled || !snap.inMatch) return;

    const ImVec2 screenBottomCenter(static_cast<float>(uiSize.width * 0.5), static_cast<float>(uiSize.height));

    for (const auto& e : snap.enemies) {
        if (!e.onScreen) continue;
        if (ff::g_Settings.espIgnoreTeam && e.isTeammate) continue;
        if (ff::g_Settings.espIgnoreKnocked && e.isKnocked) continue;
        if (e.distance > ff::g_Settings.espMaxDistance) continue;

        ImU32 col = e.isTeammate ? IM_COL32(70, 200, 255, 230)
                  : e.isKnocked  ? IM_COL32(255, 175, 45, 230)
                  : e.isBot      ? IM_COL32(255, 235, 80, 230)
                                 : IM_COL32(255, 65, 65, 240);

        float x1 = e.boxX;
        float y1 = e.boxY;
        float x2 = e.boxX + e.boxW;
        float y2 = e.boxY + e.boxH;

        if (ff::g_Settings.espBox) {
            if (ff::g_Settings.espCornerBox) {
                float cw = e.boxW * 0.25f;
                float ch = e.boxH * 0.20f;
                dl->AddLine({x1, y1}, {x1 + cw, y1}, col, 1.8f);
                dl->AddLine({x1, y1}, {x1, y1 + ch}, col, 1.8f);
                dl->AddLine({x2, y1}, {x2 - cw, y1}, col, 1.8f);
                dl->AddLine({x2, y1}, {x2, y1 + ch}, col, 1.8f);
                dl->AddLine({x1, y2}, {x1 + cw, y2}, col, 1.8f);
                dl->AddLine({x1, y2}, {x1, y2 - ch}, col, 1.8f);
                dl->AddLine({x2, y2}, {x2 - cw, y2}, col, 1.8f);
                dl->AddLine({x2, y2}, {x2, y2 - ch}, col, 1.8f);
            } else {
                dl->AddRect({x1, y1}, {x2, y2}, col, 0.0f, 0, 1.6f);
            }
        }

        if (ff::g_Settings.espSnapline) {
            dl->AddLine(screenBottomCenter, {e.rootScreen.x, e.rootScreen.y}, col, 1.2f);
        }

        if (ff::g_Settings.espHeadDot) {
            dl->AddCircleFilled({e.headScreen.x, e.headScreen.y}, 3.0f, IM_COL32(255, 255, 255, 230));
        }

        if (ff::g_Settings.espHealthBar && e.maxHP > 0) {
            float ratio = std::clamp(static_cast<float>(e.curHP) / static_cast<float>(e.maxHP), 0.0f, 1.0f);
            float barX = x1 - 5.0f;
            dl->AddRectFilled({barX - 1.0f, y1}, {barX + 2.5f, y2}, IM_COL32(0, 0, 0, 160));
            ImU32 hpCol = IM_COL32(static_cast<int>((1.0f - ratio) * 255), static_cast<int>(ratio * 255), 50, 240);
            dl->AddRectFilled({barX, y2 - e.boxH * ratio}, {barX + 1.8f, y2}, hpCol);
        }

        if (ff::g_Settings.espName || ff::g_Settings.espDistance) {
            char label[160]{};
            if (ff::g_Settings.espName && ff::g_Settings.espDistance) {
                std::snprintf(label, sizeof(label), "%s [%.0fm]", e.name.c_str(), e.distance);
            } else if (ff::g_Settings.espName) {
                std::snprintf(label, sizeof(label), "%s", e.name.c_str());
            } else {
                std::snprintf(label, sizeof(label), "%.0fm", e.distance);
            }
            ImVec2 ts = ImGui::CalcTextSize(label);
            float tx = e.headScreen.x - ts.x * 0.5f;
            float ty = y1 - ts.y - 3.0f;
            dl->AddText({tx + 1.0f, ty + 1.0f}, IM_COL32(0, 0, 0, 200), label);
            dl->AddText({tx, ty}, IM_COL32(255, 255, 255, 245), label);
        }
    }
}

- (void)drawFloatingToggle {
    ImDrawList* dl = ImGui::GetForegroundDrawList();
    if (!dl) return;
    ImVec2 p0(static_cast<float>(self.toggleRect.origin.x), static_cast<float>(self.toggleRect.origin.y));
    ImVec2 p1(p0.x + static_cast<float>(self.toggleRect.size.width), p0.y + static_cast<float>(self.toggleRect.size.height));
    ImVec2 center((p0.x + p1.x) * 0.5f, (p0.y + p1.y) * 0.5f);
    float radius = static_cast<float>(self.toggleRect.size.width) * 0.5f;

    dl->AddCircleFilled(center, radius, ff::g_Settings.menuOpen ? IM_COL32(36, 110, 210, 230) : IM_COL32(25, 28, 36, 200));
    dl->AddCircle(center, radius, IM_COL32(255, 255, 255, 180), 32, 1.5f);
    const char* txt = "FF";
    ImVec2 ts = ImGui::CalcTextSize(txt);
    dl->AddText({center.x - ts.x * 0.5f, center.y - ts.y * 0.5f}, IM_COL32(255, 255, 255, 255), txt);
}

- (void)drawMenuWindow:(const ff::GameSnapshot&)snap {
    if (!ff::g_Settings.menuOpen) return;

    ImGui::SetNextWindowPos(
        ImVec2(static_cast<float>(self.menuRect.origin.x), static_cast<float>(self.menuRect.origin.y)),
        ImGuiCond_FirstUseEver);
    ImGui::SetNextWindowSize(
        ImVec2(static_cast<float>(self.menuRect.size.width), static_cast<float>(self.menuRect.size.height)),
        ImGuiCond_FirstUseEver);

    if (ImGui::Begin("Free Fire iOS 1.135.1", &ff::g_Settings.menuOpen, ImGuiWindowFlags_NoCollapse)) {
        ImVec2 pos = ImGui::GetWindowPos();
        ImVec2 sz = ImGui::GetWindowSize();
        self.menuRect = CGRectMake(pos.x, pos.y, sz.width, sz.height);

        if (ImGui::BeginTabBar("MainTabs")) {
            if (ImGui::BeginTabItem("ESP")) {
                ImGui::Checkbox("Enable ESP", &ff::g_Settings.espEnabled);
                ImGui::Checkbox("2D Box", &ff::g_Settings.espBox);
                if (ff::g_Settings.espBox) {
                    ImGui::SameLine();
                    ImGui::Checkbox("Corner", &ff::g_Settings.espCornerBox);
                }
                ImGui::Checkbox("Snapline", &ff::g_Settings.espSnapline);
                ImGui::Checkbox("Health Bar", &ff::g_Settings.espHealthBar);
                ImGui::Checkbox("Name", &ff::g_Settings.espName);
                ImGui::SameLine();
                ImGui::Checkbox("Distance", &ff::g_Settings.espDistance);
                ImGui::Checkbox("Head Dot", &ff::g_Settings.espHeadDot);
                ImGui::Checkbox("Ignore Teammates", &ff::g_Settings.espIgnoreTeam);
                ImGui::Checkbox("Ignore Knocked", &ff::g_Settings.espIgnoreKnocked);
                ImGui::SliderFloat("Max Distance", &ff::g_Settings.espMaxDistance, 50.0f, 400.0f, "%.0f m");
                ImGui::EndTabItem();
            }

            if (ImGui::BeginTabItem("Aimbot")) {
                ImGui::Checkbox("Enable Aimbot", &ff::g_Settings.aimbotEnabled);
                ImGui::Checkbox("Show FOV Circle", &ff::g_Settings.aimShowFov);
                ImGui::SliderFloat("FOV (px)", &ff::g_Settings.aimFovPixels, 30.0f, 350.0f, "%.0f");
                ImGui::SliderFloat("Smooth", &ff::g_Settings.aimSmooth, 0.05f, 1.0f, "%.2f");

                const char* bones[] = {"Head", "Spine", "Hips"};
                int boneIdx = static_cast<int>(ff::g_Settings.aimBone);
                if (ImGui::Combo("Target Bone", &boneIdx, bones, 3)) {
                    ff::g_Settings.aimBone = static_cast<ff::AimBone>(boneIdx);
                }

                const char* triggers[] = {"Always", "When Firing", "When Sighting"};
                int trigIdx = static_cast<int>(ff::g_Settings.aimTrigger);
                if (ImGui::Combo("Trigger", &trigIdx, triggers, 3)) {
                    ff::g_Settings.aimTrigger = static_cast<ff::AimTrigger>(trigIdx);
                }

                ImGui::Checkbox("Ignore Teammates", &ff::g_Settings.aimIgnoreTeam);
                ImGui::Checkbox("Ignore Knocked", &ff::g_Settings.aimIgnoreKnocked);
                ImGui::EndTabItem();
            }

            if (ImGui::BeginTabItem("Info")) {
                ImGui::Text("Target: %s", ff::BuildTarget::kBundleId);
                ImGui::Text("Version: %s (%s)", ff::BuildTarget::kVersion, ff::BuildTarget::kBuild);
                ImGui::Separator();
                ImGui::Text("IL2CPP: %s | Match: %s",
                            snap.il2cppReady ? "Ready" : "Waiting...",
                            snap.inMatch ? "Yes" : "No");
                ImGui::Text("Tracked Entities: %zu", snap.enemies.size());
                ImGui::Separator();
                ImGui::Text("Symbol Check:");
                ImGui::BulletText("API/Cam/TF: %s / %s / %s",
                                  snap.symbols.il2cppApi ? "OK" : "NO",
                                  snap.symbols.camera ? "OK" : "NO",
                                  snap.symbols.transform ? "OK" : "NO");
                ImGui::BulletText("Players/Head/HP: %s / %s / %s",
                                  snap.symbols.playerClass ? "OK" : "NO",
                                  snap.symbols.headTF ? "OK" : "NO",
                                  snap.symbols.curHP ? "OK" : "NO");
                ImGui::BulletText("Aim/Fire/Sight: %s / %s / %s",
                                  snap.symbols.aimRot ? "OK" : "NO",
                                  snap.symbols.firing ? "OK" : "NO",
                                  snap.symbols.sighting ? "OK" : "NO");
                ImGui::EndTabItem();
            }
            ImGui::EndTabBar();
        }
    }
    ImGui::End();
}

- (void)drawInMTKView:(MTKView*)view {
    if (!ImGui::GetCurrentContext() || !self.commandQueue) return;

    MTLRenderPassDescriptor* rpd = view.currentRenderPassDescriptor;
    id<CAMetalDrawable> drawable = view.currentDrawable;
    if (!rpd || !drawable) return;

    id<MTLCommandBuffer> commandBuffer = [self.commandQueue commandBuffer];
    if (!commandBuffer) return;

    ImGuiIO& io = ImGui::GetIO();
    CGSize uiSize = view.bounds.size;
    CGFloat scale = view.contentScaleFactor > 0.0 ? view.contentScaleFactor : 1.0;
    io.DisplaySize = ImVec2(static_cast<float>(uiSize.width), static_cast<float>(uiSize.height));
    io.DisplayFramebufferScale = ImVec2(static_cast<float>(scale), static_cast<float>(scale));

    ff::GameSnapshot snap;
    ff::GameBridge::Instance().Update(static_cast<float>(uiSize.width), static_cast<float>(uiSize.height), snap);

    ImGui_ImplMetal_NewFrame(rpd);
    ImGui::NewFrame();

    [self drawESP:snap uiSize:uiSize];
    [self drawFloatingToggle];
    [self drawMenuWindow:snap];

    ImGui::Render();

    id<MTLRenderCommandEncoder> encoder = [commandBuffer renderCommandEncoderWithDescriptor:rpd];
    if (encoder) {
        [encoder pushDebugGroup:@"FFOverlay"];
        ImGui_ImplMetal_RenderDrawData(ImGui::GetDrawData(), commandBuffer, encoder);
        [encoder popDebugGroup];
        [encoder endEncoding];
    }

    [commandBuffer presentDrawable:drawable];
    [commandBuffer commit];
}

@end

namespace ff {

namespace {
FFPassThroughWindow* g_OverlayWindow = nil;
} // namespace

OverlayMenu& OverlayMenu::Instance() {
    static OverlayMenu inst;
    return inst;
}

void OverlayMenu::Start() {
    if (started_) return;
    started_ = true;

    dispatch_async(dispatch_get_main_queue(), ^{
        if (g_OverlayWindow) return;

        UIWindowScene* activeScene = nil;
        for (UIScene* scene in UIApplication.sharedApplication.connectedScenes) {
            if (scene.activationState == UISceneActivationStateForegroundActive &&
                [scene isKindOfClass:[UIWindowScene class]]) {
                activeScene = (UIWindowScene*)scene;
                break;
            }
        }

        CGRect bounds = UIScreen.mainScreen.bounds;
        FFPassThroughWindow* win = activeScene
            ? [[FFPassThroughWindow alloc] initWithWindowScene:activeScene]
            : [[FFPassThroughWindow alloc] initWithFrame:bounds];

        FFOverlayViewController* vc = [[FFOverlayViewController alloc] init];
        win.overlayVC = vc;
        win.rootViewController = vc;
        win.windowLevel = UIWindowLevelAlert + 10.0;
        win.backgroundColor = [UIColor clearColor];
        win.opaque = NO;
        win.hidden = NO;
        g_OverlayWindow = win;
    });
}

void OverlayMenu::Stop() {
    if (!started_) return;
    started_ = false;

    dispatch_async(dispatch_get_main_queue(), ^{
        if (g_OverlayWindow) {
            g_OverlayWindow.hidden = YES;
            g_OverlayWindow.rootViewController = nil;
            g_OverlayWindow = nil;
        }
    });
}

} // namespace ff
