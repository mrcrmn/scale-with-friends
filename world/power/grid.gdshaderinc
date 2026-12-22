// Strom aus dem Netz des Tals für alles, was leuchtet. Die Werte setzt ValleyLights als globale
// Shader-Parameter; steht grid_power auf 1, ändert sich nichts.

global uniform vec4 grid_dark;          // Viertel ohne Strom: kleinstes x und z, größtes x und z
global uniform vec4 grid_back;          // Viertel, das gerade wieder hochfährt
global uniform vec4 grid_power;         // Strom (0-1) im dunklen, im hochfahrenden Viertel und überall sonst

// Wie viel Strom an diesem Ort (x, z der Welt) ankommt
float grid_at(vec2 at) {
	if (all(greaterThan(at, grid_dark.xy)) && all(lessThan(at, grid_dark.zw))) {
		return grid_power.x;
	}
	if (all(greaterThan(at, grid_back.xy)) && all(lessThan(at, grid_back.zw))) {
		return grid_power.y;
	}
	return grid_power.z;
}
