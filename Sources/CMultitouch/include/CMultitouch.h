#ifndef CMULTITOUCH_H
#define CMULTITOUCH_H
#include <stdbool.h>
#include <stdint.h>

// Contact layout of Apple's private MultitouchSupport.framework (undocumented).
typedef struct { float x, y; } GLVector;
typedef struct { GLVector position, velocity; } GLReadout;
typedef struct {
    int32_t frame;
    double timestamp;
    int32_t identifier;
    int32_t state; // 3 = making touch, 4 = touching
    int32_t fingerID;
    int32_t handID;
    GLReadout normalized; // 0...1, origin bottom-left
    float size;
    int32_t unknown1;
    float angle, majorAxis, minorAxis;
    GLReadout absolute;
    int32_t unknown2[2];
    float density;
} GLTouch;

_Static_assert(sizeof(GLTouch) == 96, "unexpected contact layout");

typedef void (*GLFrameHandler)(int32_t device, const GLTouch *touches, int32_t count,
                               double timestamp, float widthMM, float heightMM);

/// Starts every trackpad and returns how many were started, or -1 if the framework is unavailable.
/// The handler runs on a framework thread.
int32_t GLStart(GLFrameHandler handler);
void GLStop(void);
/// Surface size of a started device in millimetres.
GLVector GLSurface(int32_t device);
/// Plays one haptic tick on a started device: 3 = weak, 4 = medium, 6 = strong.
/// Returns false if the device has no haptic motor.
bool GLHaptic(int32_t device, int32_t pattern);
#endif
