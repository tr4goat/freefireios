TARGET := iphone:clang:latest:14.0
ARCHS := arm64

include $(THEOS)/makefiles/common.mk

TWEAK_NAME := FreeFireMenu

FreeFireMenu_FILES := \
	src/Entry.mm \
	src/Il2CppResolver.mm \
	src/GameBridge.mm \
	src/OverlayMenu.mm \
	external/imgui/imgui.cpp \
	external/imgui/imgui_draw.cpp \
	external/imgui/imgui_tables.cpp \
	external/imgui/imgui_widgets.cpp \
	external/imgui/backends/imgui_impl_metal.mm

FreeFireMenu_CCFLAGS := -std=c++20 -O2 -Isrc -Iexternal/imgui -Iexternal/imgui/backends
FreeFireMenu_OBJCCFLAGS := -std=c++20 -O2 -fobjc-arc -Isrc -Iexternal/imgui -Iexternal/imgui/backends
FreeFireMenu_FRAMEWORKS := Foundation UIKit Metal MetalKit QuartzCore

include $(THEOS_MAKE_PATH)/tweak.mk
