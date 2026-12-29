#pragma once

#include <cstddef>
#include <cstdint>
#include <string>

namespace ff {

// Opaque IL2CPP runtime types
struct Il2CppDomain;
struct Il2CppAssembly;
struct Il2CppImage;
struct Il2CppClass;
struct Il2CppObject;
struct Il2CppString;
struct Il2CppArray;
struct Il2CppType;
struct MethodInfo;
struct FieldInfo;

class Il2CppResolver {
public:
    static Il2CppResolver& Instance();

    // Resolves il2cpp_* exports from UnityFramework and attaches current thread if needed.
    bool Initialize();
    bool IsReady() const { return ready_; }

    void EnsureThreadAttached();

    Il2CppImage* GetImageByName(const char* assemblyName);
    Il2CppClass* GetClass(const char* assemblyName, const char* ns, const char* name);

    const MethodInfo* GetMethod(Il2CppClass* klass, const char* name, int argCount);
    FieldInfo* GetField(Il2CppClass* klass, const char* name);

    Il2CppObject* Invoke(const MethodInfo* method, void* obj, void** params);
    bool GetFieldValue(void* obj, FieldInfo* field, void* outValue);
    Il2CppObject* GetTypeObject(Il2CppClass* klass);

    std::string ReadString(Il2CppString* str);
    size_t GetArrayLength(Il2CppArray* arr);
    Il2CppObject* GetArrayElement(Il2CppArray* arr, size_t index);

private:
    Il2CppResolver() = default;

    bool ready_ = false;
    Il2CppDomain* domain_ = nullptr;

    using fn_domain_get = Il2CppDomain* (*)();
    using fn_thread_attach = void* (*)(Il2CppDomain*);
    using fn_domain_get_assemblies = const Il2CppAssembly** (*)(const Il2CppDomain*, size_t*);
    using fn_assembly_get_image = const Il2CppImage* (*)(const Il2CppAssembly*);
    using fn_image_get_name = const char* (*)(const Il2CppImage*);
    using fn_class_from_name = Il2CppClass* (*)(const Il2CppImage*, const char*, const char*);
    using fn_class_get_method_from_name = const MethodInfo* (*)(Il2CppClass*, const char*, int);
    using fn_class_get_field_from_name = FieldInfo* (*)(Il2CppClass*, const char*);
    using fn_field_get_value = void (*)(Il2CppObject*, FieldInfo*, void*);
    using fn_runtime_invoke = Il2CppObject* (*)(const MethodInfo*, void*, void**, Il2CppObject**);
    using fn_object_unbox = void* (*)(Il2CppObject*);
    using fn_class_get_type = const Il2CppType* (*)(Il2CppClass*);
    using fn_type_get_object = Il2CppObject* (*)(const Il2CppType*);
    using fn_string_chars = const char16_t* (*)(Il2CppString*);
    using fn_string_length = int32_t (*)(Il2CppString*);
    using fn_array_length = uint32_t (*)(Il2CppArray*);

public:
    fn_object_unbox object_unbox = nullptr;

private:
    fn_domain_get domain_get_ = nullptr;
    fn_thread_attach thread_attach_ = nullptr;
    fn_domain_get_assemblies domain_get_assemblies_ = nullptr;
    fn_assembly_get_image assembly_get_image_ = nullptr;
    fn_image_get_name image_get_name_ = nullptr;
    fn_class_from_name class_from_name_ = nullptr;
    fn_class_get_method_from_name class_get_method_from_name_ = nullptr;
    fn_class_get_field_from_name class_get_field_from_name_ = nullptr;
    fn_field_get_value field_get_value_ = nullptr;
    fn_runtime_invoke runtime_invoke_ = nullptr;
    fn_class_get_type class_get_type_ = nullptr;
    fn_type_get_object type_get_object_ = nullptr;
    fn_string_chars string_chars_ = nullptr;
    fn_string_length string_length_ = nullptr;
    fn_array_length array_length_ = nullptr;
};

} // namespace ff
