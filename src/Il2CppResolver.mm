#include "Il2CppResolver.hpp"

#include <cstring>
#include <dlfcn.h>
#include <mach-o/dyld.h>

namespace ff {

namespace {

void* FindUnityFrameworkHandle() {
    if (void* h = dlopen("Frameworks/UnityFramework.framework/UnityFramework", RTLD_NOLOAD)) {
        return h;
    }
    uint32_t count = _dyld_image_count();
    for (uint32_t i = 0; i < count; ++i) {
        const char* name = _dyld_get_image_name(i);
        if (name && std::strstr(name, "UnityFramework") != nullptr) {
            if (void* h = dlopen(name, RTLD_NOLOAD)) {
                return h;
            }
        }
    }
    return RTLD_DEFAULT;
}

template <typename Fn>
bool ResolveSym(void* handle, const char* name, Fn& out) {
    void* sym = dlsym(handle, name);
    if (!sym && handle != RTLD_DEFAULT) {
        sym = dlsym(RTLD_DEFAULT, name);
    }
    out = reinterpret_cast<Fn>(sym);
    return out != nullptr;
}

} // namespace

Il2CppResolver& Il2CppResolver::Instance() {
    static Il2CppResolver inst;
    return inst;
}

bool Il2CppResolver::Initialize() {
    if (ready_) return true;

    void* handle = FindUnityFrameworkHandle();
    bool ok = true;
    ok &= ResolveSym(handle, "il2cpp_domain_get", domain_get_);
    ok &= ResolveSym(handle, "il2cpp_thread_attach", thread_attach_);
    ok &= ResolveSym(handle, "il2cpp_domain_get_assemblies", domain_get_assemblies_);
    ok &= ResolveSym(handle, "il2cpp_assembly_get_image", assembly_get_image_);
    ok &= ResolveSym(handle, "il2cpp_image_get_name", image_get_name_);
    ok &= ResolveSym(handle, "il2cpp_class_from_name", class_from_name_);
    ok &= ResolveSym(handle, "il2cpp_class_get_method_from_name", class_get_method_from_name_);
    ok &= ResolveSym(handle, "il2cpp_class_get_field_from_name", class_get_field_from_name_);
    ok &= ResolveSym(handle, "il2cpp_field_get_value", field_get_value_);
    ok &= ResolveSym(handle, "il2cpp_runtime_invoke", runtime_invoke_);
    ok &= ResolveSym(handle, "il2cpp_object_unbox", object_unbox);
    ok &= ResolveSym(handle, "il2cpp_class_get_type", class_get_type_);
    ok &= ResolveSym(handle, "il2cpp_type_get_object", type_get_object_);
    ok &= ResolveSym(handle, "il2cpp_string_chars", string_chars_);
    ok &= ResolveSym(handle, "il2cpp_string_length", string_length_);
    ok &= ResolveSym(handle, "il2cpp_array_length", array_length_);

    if (!ok) return false;

    domain_ = domain_get_();
    if (!domain_) return false;

    thread_attach_(domain_);
    ready_ = true;
    return true;
}

void Il2CppResolver::EnsureThreadAttached() {
    if (ready_ && domain_ && thread_attach_) {
        thread_attach_(domain_);
    }
}

Il2CppImage* Il2CppResolver::GetImageByName(const char* assemblyName) {
    if (!ready_ || !domain_ || !assemblyName) return nullptr;

    size_t count = 0;
    const Il2CppAssembly** assemblies = domain_get_assemblies_(domain_, &count);
    if (!assemblies || count == 0 || count > 512) return nullptr;

    for (size_t i = 0; i < count; ++i) {
        if (!assemblies[i]) continue;
        const Il2CppImage* img = assembly_get_image_(assemblies[i]);
        if (!img) continue;
        const char* imgName = image_get_name_(img);
        if (!imgName) continue;

        if (std::strcmp(imgName, assemblyName) == 0) {
            return const_cast<Il2CppImage*>(img);
        }
        // Match without ".dll" suffix
        size_t len = std::strlen(assemblyName);
        if (std::strncmp(imgName, assemblyName, len) == 0 &&
            (imgName[len] == '\0' || std::strcmp(imgName + len, ".dll") == 0)) {
            return const_cast<Il2CppImage*>(img);
        }
    }
    return nullptr;
}

Il2CppClass* Il2CppResolver::GetClass(const char* assemblyName, const char* ns, const char* name) {
    Il2CppImage* img = GetImageByName(assemblyName);
    if (!img || !name) return nullptr;
    return class_from_name_(img, ns ? ns : "", name);
}

const MethodInfo* Il2CppResolver::GetMethod(Il2CppClass* klass, const char* name, int argCount) {
    if (!ready_ || !klass || !name) return nullptr;
    return class_get_method_from_name_(klass, name, argCount);
}

FieldInfo* Il2CppResolver::GetField(Il2CppClass* klass, const char* name) {
    if (!ready_ || !klass || !name) return nullptr;
    return class_get_field_from_name_(klass, name);
}

Il2CppObject* Il2CppResolver::Invoke(const MethodInfo* method, void* obj, void** params) {
    if (!ready_ || !method) return nullptr;
    Il2CppObject* exc = nullptr;
    Il2CppObject* res = runtime_invoke_(method, obj, params, &exc);
    if (exc != nullptr) {
        return nullptr;
    }
    return res;
}

bool Il2CppResolver::GetFieldValue(void* obj, FieldInfo* field, void* outValue) {
    if (!ready_ || !obj || !field || !outValue) return false;
    field_get_value_(reinterpret_cast<Il2CppObject*>(obj), field, outValue);
    return true;
}

Il2CppObject* Il2CppResolver::GetTypeObject(Il2CppClass* klass) {
    if (!ready_ || !klass) return nullptr;
    const Il2CppType* t = class_get_type_(klass);
    if (!t) return nullptr;
    return type_get_object_(t);
}

std::string Il2CppResolver::ReadString(Il2CppString* str) {
    if (!ready_ || !str) return {};
    int32_t len = string_length_(str);
    if (len <= 0 || len > 128) return {};
    const char16_t* chars = string_chars_(str);
    if (!chars) return {};

    std::string out;
    out.reserve(static_cast<size_t>(len));
    for (int32_t i = 0; i < len; ++i) {
        char16_t c = chars[i];
        if (c < 0x80) {
            out.push_back(static_cast<char>(c));
        } else if (c < 0x800) {
            out.push_back(static_cast<char>(0xC0 | (c >> 6)));
            out.push_back(static_cast<char>(0x80 | (c & 0x3F)));
        } else {
            out.push_back(static_cast<char>(0xE0 | (c >> 12)));
            out.push_back(static_cast<char>(0x80 | ((c >> 6) & 0x3F)));
            out.push_back(static_cast<char>(0x80 | (c & 0x3F)));
        }
    }
    return out;
}

size_t Il2CppResolver::GetArrayLength(Il2CppArray* arr) {
    if (!ready_ || !arr) return 0;
    return static_cast<size_t>(array_length_(arr));
}

Il2CppObject* Il2CppResolver::GetArrayElement(Il2CppArray* arr, size_t index) {
    if (!ready_ || !arr) return nullptr;
    if (index >= GetArrayLength(arr)) return nullptr;
    // Il2CppArray header on arm64: klass(8) + monitor(8) + bounds(8) + max_length(8) = 32 bytes
    auto** vec = reinterpret_cast<Il2CppObject**>(reinterpret_cast<uint8_t*>(arr) + sizeof(void*) * 4);
    return vec[index];
}

} // namespace ff
