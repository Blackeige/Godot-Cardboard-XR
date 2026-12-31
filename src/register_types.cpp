#include <gdextension_interface.h>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>

#include "cardboard_xr_interface.h"

using namespace godot;

static void initialize_module(ModuleInitializationLevel p_level) {
    if (p_level == MODULE_INITIALIZATION_LEVEL_SCENE) GDREGISTER_CLASS(CardboardXRInterface);
}
static void uninitialize_module(ModuleInitializationLevel) {}

extern "C" GDExtensionBool GDE_EXPORT godot_cardboard_init(GDExtensionInterfaceGetProcAddress p_get_proc_address,
        GDExtensionClassLibraryPtr p_library, GDExtensionInitialization *r_initialization) {
    GDExtensionBinding::InitObject init(p_get_proc_address, p_library, r_initialization);
    init.register_initializer(initialize_module);
    init.register_terminator(uninitialize_module);
    init.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
    return init.init();
}
