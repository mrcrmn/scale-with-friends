// Adaptive Trigger des DualSense unter macOS, über Apples GameController-Framework.
// GDExtension ohne godot-cpp: eine abstrakte Klasse „DualSenseTriggers“, nur statische Methoden, gedacht für
// ClassDB.class_call_static() (siehe core/pad/trigger_feel.gd). Bauen mit ../build.sh.
#import <Foundation/Foundation.h>
#import <GameController/GameController.h>
#include "gdextension_interface.h"

enum { ZONES = 10 };   // so viele Druckzonen kennt der Trigger
enum { OFF, RESIST, WEAPON, VIBRATE, SLOPE, RESIST_ZONES, VIBRATE_ZONES };

typedef struct { uint64_t raw; } Name;      // StringName und String belegen je 8 Byte
typedef struct { uint64_t raw[2]; } Floats; // PackedFloat32Array

static GDExtensionClassLibraryPtr library;
static GDExtensionInterfaceStringNameNewWithLatin1Chars new_name;
static GDExtensionInterfaceStringNewWithLatin1Chars new_string;
static GDExtensionInterfaceClassdbRegisterExtensionClass6 add_class;
static GDExtensionInterfaceClassdbRegisterExtensionClassMethod add_method;
static GDExtensionInterfaceClassdbUnregisterExtensionClass drop_class;
static GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst float_at;
static GDExtensionVariantFromTypeConstructorFunc from_bool, from_int, from_float;
static GDExtensionTypeFromVariantConstructorFunc to_bool, to_int, to_floats;
static GDExtensionPtrDestructor free_name, free_string, free_floats;

// --- Der Controller ------------------------------------------------------------------------------

static GCDualSenseAdaptiveTrigger *trigger(BOOL right) API_AVAILABLE(macos(11.3)) {
	for (GCController *c in GCController.controllers) {
		if ([c.extendedGamepad isKindOfClass:GCDualSenseGamepad.class]) {
			GCDualSenseGamepad *pad = (GCDualSenseGamepad *)c.extendedGamepad;
			return right ? pad.rightTrigger : pad.leftTrigger;
		}
	}
	return nil;
}

static float unit(float v) { return v > 0.0f ? (v < 1.0f ? v : 1.0f) : 0.0f; }   // fängt auch NaN ab

// Setzt einen Effekt; was dieses macOS nicht kann, meldet NO und ändert nichts.
static BOOL apply(BOOL right, int64_t mode, const float *in) API_AVAILABLE(macos(11.3)) {
	GCDualSenseAdaptiveTrigger *t = trigger(right);
	if (t == nil) return NO;
	float v[ZONES + 1];
	for (int i = 0; i <= ZONES; i++) v[i] = unit(in[i]);
	float end = MAX(v[1], MIN(v[0] + 0.05f, 1.0f));   // Apple verlangt: Ende hinter dem Anfang
	switch (mode) {
		case OFF: [t setModeOff]; return YES;
		case RESIST: [t setModeFeedbackWithStartPosition:v[0] resistiveStrength:v[1]]; return YES;
		case WEAPON: [t setModeWeaponWithStartPosition:MIN(v[0], 0.9f) endPosition:end resistiveStrength:v[2]]; return YES;
		case VIBRATE: [t setModeVibrationWithStartPosition:v[0] amplitude:v[1] frequency:v[2]]; return YES;
	}
	if (@available(macOS 12.3, *)) {
		GCDualSenseAdaptiveTriggerPositionalResistiveStrengths zones;
		GCDualSenseAdaptiveTriggerPositionalAmplitudes beats;
		for (int i = 0; i < ZONES; i++) zones.values[i] = beats.values[i] = v[i];
		switch (mode) {
			case SLOPE:
				[t setModeSlopeFeedbackWithStartPosition:MIN(v[0], 0.9f) endPosition:end startStrength:v[2] endStrength:v[3]];
				return YES;
			case RESIST_ZONES: [t setModeFeedbackWithResistiveStrengths:zones]; return YES;
			case VIBRATE_ZONES: [t setModeVibrationWithAmplitudes:beats frequency:v[ZONES]]; return YES;
		}
	}
	return NO;
}

// --- Methoden für Godot --------------------------------------------------------------------------

#define CALL(name) static void name(void *data, GDExtensionClassInstancePtr self, const GDExtensionConstVariantPtr *args, \
	GDExtensionInt count, GDExtensionVariantPtr ret, GDExtensionCallError *err)

static BOOL enough(GDExtensionInt count, int need, GDExtensionCallError *err) {
	err->error = count < need ? GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS
		: count > need ? GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS : GDEXTENSION_CALL_OK;
	err->expected = need;
	return count == need;
}

static BOOL side(GDExtensionConstVariantPtr arg) {
	GDExtensionBool right = 0;
	to_bool(&right, (GDExtensionVariantPtr)arg);
	return right != 0;
}

// ready() -> bool: Ein DualSense ist da.
CALL(call_ready) {
	if (!enough(count, 0, err)) return;
	GDExtensionBool out = 0;
	if (@available(macOS 11.3, *)) out = trigger(YES) != nil;
	from_bool(ret, &out);
}

// put(right: bool, mode: int, values: PackedFloat32Array) -> bool
CALL(call_put) {
	if (!enough(count, 3, err)) return;
	int64_t mode = 0;
	Floats list = {{0, 0}};
	to_int(&mode, (GDExtensionVariantPtr)args[1]);
	to_floats(&list, (GDExtensionVariantPtr)args[2]);
	float v[ZONES + 1] = {0};
	for (int i = 0; i <= ZONES; i++) {
		const float *p = float_at(&list, i);
		if (p == NULL) break;                  // kürzere Liste: der Rest bleibt 0
		v[i] = *p;
	}
	free_floats(&list);
	GDExtensionBool out = 0;
	if (@available(macOS 11.3, *)) out = apply(side(args[0]), mode, v);
	from_bool(ret, &out);
}

// mode(right: bool) -> int: was der Controller selbst meldet, −1 = keiner da
CALL(call_mode) {
	if (!enough(count, 1, err)) return;
	int64_t out = -1;
	if (@available(macOS 11.3, *)) {
		GCDualSenseAdaptiveTrigger *t = trigger(side(args[0]));
		if (t != nil) out = t.mode;
	}
	from_int(ret, &out);
}

// status(right: bool) -> int: GCDualSenseAdaptiveTriggerStatus, −1 = unbekannt
CALL(call_status) {
	if (!enough(count, 1, err)) return;
	int64_t out = -1;
	if (@available(macOS 11.3, *)) {
		GCDualSenseAdaptiveTrigger *t = trigger(side(args[0]));
		if (t != nil) out = t.status;
	}
	from_int(ret, &out);
}

// arm(right: bool) -> float: Stellung des Triggers 0–1
CALL(call_arm) {
	if (!enough(count, 1, err)) return;
	double out = 0.0;
	if (@available(macOS 11.3, *)) out = trigger(side(args[0])).armPosition;
	from_float(ret, &out);
}

// --- Anmelden ------------------------------------------------------------------------------------

static void method(const char *id, GDExtensionClassMethodCall call, GDExtensionVariantType result, int argc,
		const GDExtensionVariantType *types) {
	Name cls, name, empty;
	Name hint;
	new_name(&cls, "DualSenseTriggers", 0);
	new_name(&name, id, 0);
	new_name(&empty, "", 0);
	new_string(&hint, "");
	GDExtensionPropertyInfo out = {result, &empty, &empty, 0, &hint, 6};
	GDExtensionPropertyInfo in[3];
	GDExtensionClassMethodArgumentMetadata meta[3] = {0};
	for (int i = 0; i < argc; i++) in[i] = (GDExtensionPropertyInfo){types[i], &empty, &empty, 0, &hint, 6};
	GDExtensionClassMethodInfo info = {0};
	info.name = &name;
	info.call_func = call;      // ptrcall fehlt: gerufen wird nur über ClassDB.class_call_static()
	info.method_flags = GDEXTENSION_METHOD_FLAG_NORMAL | GDEXTENSION_METHOD_FLAG_STATIC;
	info.has_return_value = 1;
	info.return_value_info = &out;
	info.argument_count = (uint32_t)argc;
	info.arguments_info = in;
	info.arguments_metadata = meta;
	add_method(library, &cls, &info);
	free_string(&hint);
	free_name(&empty);
	free_name(&name);
	free_name(&cls);
}

static void never_free(void *data, GDExtensionClassInstancePtr self) {}

static void start(void *data, GDExtensionInitializationLevel level) {
	if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
	Name cls, parent;
	new_name(&cls, "DualSenseTriggers", 0);
	new_name(&parent, "Object", 0);
	GDExtensionClassCreationInfo6 info = {0};
	info.is_abstract = 1;
	info.is_exposed = 1;
	info.free_instance_func = never_free;
	add_class(library, &cls, &parent, &info);
	free_name(&parent);
	free_name(&cls);
	const GDExtensionVariantType b = GDEXTENSION_VARIANT_TYPE_BOOL, i = GDEXTENSION_VARIANT_TYPE_INT;
	const GDExtensionVariantType put[3] = {b, i, GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY};
	method("ready", call_ready, b, 0, NULL);
	method("put", call_put, b, 3, put);
	method("mode", call_mode, i, 1, &b);
	method("status", call_status, i, 1, &b);
	method("arm", call_arm, GDEXTENSION_VARIANT_TYPE_FLOAT, 1, &b);
}

static void stop(void *data, GDExtensionInitializationLevel level) {
	if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
	const float none[ZONES + 1] = {0};
	if (@available(macOS 11.3, *)) {           // niemand soll mit einem steifen Trigger zurückbleiben
		apply(NO, OFF, none);
		apply(YES, OFF, none);
	}
	Name cls;
	new_name(&cls, "DualSenseTriggers", 0);
	drop_class(library, &cls);
	free_name(&cls);
}

__attribute__((visibility("default")))
GDExtensionBool dualsense_triggers_init(GDExtensionInterfaceGetProcAddress get, GDExtensionClassLibraryPtr lib,
		GDExtensionInitialization *init) {
	library = lib;
	new_name = (GDExtensionInterfaceStringNameNewWithLatin1Chars)get("string_name_new_with_latin1_chars");
	new_string = (GDExtensionInterfaceStringNewWithLatin1Chars)get("string_new_with_latin1_chars");
	add_class = (GDExtensionInterfaceClassdbRegisterExtensionClass6)get("classdb_register_extension_class6");
	add_method = (GDExtensionInterfaceClassdbRegisterExtensionClassMethod)get("classdb_register_extension_class_method");
	drop_class = (GDExtensionInterfaceClassdbUnregisterExtensionClass)get("classdb_unregister_extension_class");
	float_at = (GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst)get("packed_float32_array_operator_index_const");
	GDExtensionInterfaceGetVariantFromTypeConstructor from = (GDExtensionInterfaceGetVariantFromTypeConstructor)get("get_variant_from_type_constructor");
	GDExtensionInterfaceGetVariantToTypeConstructor to = (GDExtensionInterfaceGetVariantToTypeConstructor)get("get_variant_to_type_constructor");
	GDExtensionInterfaceVariantGetPtrDestructor destroy = (GDExtensionInterfaceVariantGetPtrDestructor)get("variant_get_ptr_destructor");
	if (!new_name || !new_string || !add_class || !add_method || !drop_class || !float_at || !from || !to || !destroy) return 0;
	from_bool = from(GDEXTENSION_VARIANT_TYPE_BOOL);
	from_int = from(GDEXTENSION_VARIANT_TYPE_INT);
	from_float = from(GDEXTENSION_VARIANT_TYPE_FLOAT);
	to_bool = to(GDEXTENSION_VARIANT_TYPE_BOOL);
	to_int = to(GDEXTENSION_VARIANT_TYPE_INT);
	to_floats = to(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY);
	free_name = destroy(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
	free_string = destroy(GDEXTENSION_VARIANT_TYPE_STRING);
	free_floats = destroy(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY);
	init->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
	init->userdata = NULL;
	init->initialize = start;
	init->deinitialize = stop;
	return 1;
}
