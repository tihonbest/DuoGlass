# DuoGlass

**Gyroscope-driven iPhone Duo frosted-glass fold illusion for jailbroken iPhone 7.**

Target: iPhone 7 (A10), iOS 15.8.7, Dopamine 3.x rootless, Sileo.

## The actual effect

DuoGlass is not an app-launch animation. It recreates the iPhone Duo folding illusion on a conventional flat phone:

1. Hold the phone flat with the display facing upward. This is the zero-fold pose.
2. Roll the device around its long screen-space axis, like closing a book.
3. Core Motion estimates gravity roll, unwraps the angle, doubles it and clamps the virtual fold to ±180°.
4. A frozen snapshot of the SpringBoard surface is rendered as if it remains on a stationary plane in space.
5. The physical screen becomes a virtual frosted-glass pane: perspective reprojection, blur, light attenuation, subtle reflection and black falloff are calculated per pixel in a Metal fragment shader.
6. Returning the phone to the calibrated pose restores the live SpringBoard surface.

The motion model follows the gravity-based roll mapping described by the open-source iPhone Solo project. The optical model follows the fixed UI plane, stationary eye and ray-projection model described by DuoLikeAnimation. See Credits and references below.

## Current implementation (prototype)

- MotionEngine.m: Core Motion device-motion stream, gravity roll extraction, angle unwrapping, doubled fold angle and low-latency smoothing.
- FoldRenderer.m: Metal render pipeline compiled from source at runtime; uploads a captured UI image and draws a full-screen quad.
- Tweak.x: SpringBoard-only bootstrap, captures a settled SpringBoard image, shows the renderer while the device is tilted and removes it when the device returns to the flat pose.
- DuoGlass.plist: injection restricted to SpringBoard.
- Rootless Theos packaging and GitHub Actions build.

## Important scope and limitations

**This first proof of concept is SpringBoard-only.** It is intended to demonstrate the real motion-driven optical illusion on the Home Screen. It does not yet transform arbitrary third-party app interfaces. Capturing and reprojecting every app's live UI system-wide requires a separate integration strategy and careful handling of secure surfaces, keyboard windows, overlays, app transitions and performance. iOS 15 does not provide a public system-wide API for silently capturing arbitrary app windows.

The snapshot is intentionally frozen during the fold, because the illusion requires the original image to remain in its calibrated world plane. It is refreshed when the phone returns to the flat pose. Dynamic video and secure content are not part of this prototype.

The exact gravity axis and sign must be verified on the physical iPhone 7. If the fold moves in the wrong direction, the sign can be corrected without changing the optical model.

## Build

GitHub Actions builds a rootless arm64 Debian package:

    make clean
    make package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless

The .deb is available as an Actions artifact after a successful run.

## Safety and recovery

This is experimental software that injects into SpringBoard. Keep Dopamine safe mode / tweak-disabling recovery available. Do not install a failed or unverified build. Remove DuoGlass in Sileo if SpringBoard becomes unstable or battery/performance impact is noticeable.

## Roadmap

- [x] Rootless Theos project
- [x] Core Motion gravity-roll engine
- [x] Runtime Metal shader compiler and fold renderer
- [x] SpringBoard snapshot overlay prototype
- [ ] Verify sensor sign, axis and calibration on iPhone 7
- [ ] Validate shader orientation, image scale and performance on A10
- [ ] Add preferences for sensitivity, eye distance, blur and fold intensity
- [ ] Investigate safe per-app integration for a later system-wide build
- [ ] Release a tested .deb

## Credits and references

- iPhone Solo (https://github.com/soloiaros/iphone-solo) — gravity-driven roll mapping and the fold/blur visual reference. Its repository currently has no declared license; DuoGlass uses it as a behavioral reference and does not copy its source.
- DuoLikeAnimation (https://github.com/elijah-semyonov/DuoLikeAnimation) — fixed UI plane, stationary eye, ray projection and frosted-glass optical model. MIT License. DuoGlass implements its own Objective-C/Metal version.

DuoGlass is an independent implementation and is not affiliated with Apple.
