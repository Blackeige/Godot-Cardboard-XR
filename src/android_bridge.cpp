// JNI entry point called by GodotCardboardPlugin.java.
#include <jni.h>

namespace gcb::backend {
void initialize_android(JavaVM *vm, jobject activity);
}

extern "C" JNIEXPORT void JNICALL
Java_org_godotcardboard_GodotCardboardPlugin_nativeInit(JNIEnv *env, jclass, jobject activity) {
    JavaVM *vm = nullptr;
    if (env->GetJavaVM(&vm) != JNI_OK || vm == nullptr || activity == nullptr) return;
    gcb::backend::initialize_android(vm, activity);
}
