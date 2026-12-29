#include "CMultitouch.h"
#include <CoreFoundation/CoreFoundation.h>
#include <dlfcn.h>

typedef void *MTDeviceRef;
// Must return 0: on macOS 27 any other value suppresses the system's own gestures.
typedef int32_t (*MTFrameCallback)(MTDeviceRef, GLTouch *, int32_t, double, int32_t);

static CFArrayRef (*createList)(void);
static void (*registerCallback)(MTDeviceRef, MTFrameCallback);
static void (*unregisterCallback)(MTDeviceRef, MTFrameCallback);
static int32_t (*startDevice)(MTDeviceRef, int32_t);
static int32_t (*stopDevice)(MTDeviceRef);
static int32_t (*surfaceSize)(MTDeviceRef, int32_t *, int32_t *);

// Haptics are optional: gestures work without them.
static int32_t (*deviceID)(MTDeviceRef, uint64_t *);
static CFTypeRef (*createActuator)(uint64_t);
static int32_t (*openActuator)(CFTypeRef);
static int32_t (*closeActuator)(CFTypeRef);
static int32_t (*actuate)(CFTypeRef, int32_t, uint32_t, float, float);

#define MAX_DEVICES 8
static struct { MTDeviceRef ref; float width, height; CFTypeRef actuator; } devices[MAX_DEVICES];
static int32_t deviceCount = 0;
static CFArrayRef deviceList = NULL;
static GLFrameHandler frameHandler = NULL;

static int32_t onFrame(MTDeviceRef device, GLTouch *touches, int32_t count, double timestamp, int32_t frame) {
    for (int32_t i = 0; i < deviceCount; i++) {
        if (devices[i].ref == device && frameHandler) {
            frameHandler(i, touches, count, timestamp, devices[i].width, devices[i].height);
            break;
        }
    }
    return 0;
}

static bool loadFramework(void) {
    if (createList) return true;
    void *h = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW);
    if (!h) return false;
    registerCallback = dlsym(h, "MTRegisterContactFrameCallback");
    unregisterCallback = dlsym(h, "MTUnregisterContactFrameCallback");
    startDevice = dlsym(h, "MTDeviceStart");
    stopDevice = dlsym(h, "MTDeviceStop");
    surfaceSize = dlsym(h, "MTDeviceGetSensorSurfaceDimensions");
    if (!registerCallback || !unregisterCallback || !startDevice || !stopDevice || !surfaceSize) return false;
    deviceID = dlsym(h, "MTDeviceGetDeviceID");
    createActuator = dlsym(h, "MTActuatorCreateFromDeviceID");
    openActuator = dlsym(h, "MTActuatorOpen");
    closeActuator = dlsym(h, "MTActuatorClose");
    actuate = dlsym(h, "MTActuatorActuate");
    createList = dlsym(h, "MTDeviceCreateList");
    return createList != NULL;
}

static CFTypeRef makeActuator(MTDeviceRef device) {
    uint64_t id = 0;
    if (!deviceID || !createActuator || !openActuator || !closeActuator || !actuate) return NULL;
    if (deviceID(device, &id) != 0) return NULL;
    CFTypeRef actuator = createActuator(id);
    if (actuator && openActuator(actuator) != 0) { CFRelease(actuator); actuator = NULL; }
    return actuator;
}

int32_t GLStart(GLFrameHandler handler) {
    if (!loadFramework()) return -1;
    GLStop();
    frameHandler = handler;
    deviceList = createList();
    if (!deviceList) return 0;
    CFIndex n = CFArrayGetCount(deviceList);
    for (CFIndex i = 0; i < n && deviceCount < MAX_DEVICES; i++) {
        MTDeviceRef d = (MTDeviceRef)CFArrayGetValueAtIndex(deviceList, i);
        int32_t w = 0, h = 0; // hundredths of a millimetre
        surfaceSize(d, &w, &h);
        if (w < 8000 || h < 5000) continue; // Touch Bar, Magic Mouse
        devices[deviceCount].ref = d;
        devices[deviceCount].width = w / 100.0f;
        devices[deviceCount].height = h / 100.0f;
        devices[deviceCount].actuator = makeActuator(d);
        deviceCount++;
    }
    for (int32_t i = 0; i < deviceCount; i++) {
        registerCallback(devices[i].ref, onFrame);
        startDevice(devices[i].ref, 0);
    }
    return deviceCount;
}

void GLStop(void) {
    for (int32_t i = 0; i < deviceCount; i++) {
        unregisterCallback(devices[i].ref, onFrame);
        stopDevice(devices[i].ref);
        if (devices[i].actuator) {
            closeActuator(devices[i].actuator);
            CFRelease(devices[i].actuator);
            devices[i].actuator = NULL;
        }
    }
    deviceCount = 0;
    if (deviceList) { CFRelease(deviceList); deviceList = NULL; }
}

bool GLHaptic(int32_t device, int32_t pattern) {
    if (device < 0 || device >= deviceCount || !devices[device].actuator) return false;
    return actuate(devices[device].actuator, pattern, 0, 0, 0) == 0;
}

GLVector GLSurface(int32_t device) {
    GLVector size = {1, 1};
    if (device >= 0 && device < deviceCount) {
        size.x = devices[device].width;
        size.y = devices[device].height;
    }
    return size;
}
