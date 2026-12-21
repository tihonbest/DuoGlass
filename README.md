# DuoGlass

**A frosted-glass app-transition experiment for iOS 15 SpringBoard.**

DuoGlass is an open-source jailbreak tweak prototype targeting the iPhone 7 on iOS 15.8.x with the Dopamine rootless jailbreak.

> Status: experimental prototype (0.1.0). A successful CI build proves packaging and compilation only. It does not prove that the visual effect is correctly placed or timed on a physical device.

## Target

| Item | Target |
|---|---|
| Device | iPhone 7 (A10, arm64) |
| OS | iOS 15.8.x |
| Jailbreak | Dopamine 3.x |
| Package manager | Sileo |
| Package scheme | Rootless |
| Language | Objective-C / Logos |
| Build | Theos + GitHub Actions |

## Current prototype

- Injects only into SpringBoard.
- Hooks the SpringBoard workspace transition request execution path.
- Creates a non-interactive `UIVisualEffectView` using the system ultra-thin material blur.
- Animates the overlay in, briefly holds it, and fades it out.
- Removes any previous overlay before creating another, avoiding stacked blur views.
- Logs transition-hook availability and basic lifecycle information.
- Builds a rootless `iphoneos-arm64` Debian package through GitHub Actions.

## Important limitations

The current overlay is inserted into a SpringBoard-owned window. iOS app transitions span multiple processes and system windows, so the overlay may only appear during the SpringBoard-owned part of the transition. Full-screen coverage across the complete app-open and app-close animation is not yet verified.

Private SpringBoard classes and methods are undocumented and can vary between iOS releases. The hook is guarded by class availability, but only on-device testing can establish whether the method is called on iOS 15.8.7.

DuoGlass does not modify app data, network settings, passcodes, or security controls.

## Build

The GitHub Actions workflow builds the rootless package automatically on pushes, pull requests, and manual dispatch.

To build locally with Theos:

```sh
make clean
make package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless
```

The resulting Debian package is placed in `packages/`.

## Install and remove

Install the generated `.deb` through Sileo. For the first device test, keep a way to disable or uninstall the tweak available. If SpringBoard becomes unstable, use Dopamine's safe mode / tweak-disabling recovery options and uninstall DuoGlass from Sileo.

Do not install a package from an Actions run that failed, or one whose architecture is not `iphoneos-arm64`.

## Roadmap

- [x] Rootless Theos project skeleton
- [x] SpringBoard-only injection filter
- [x] Initial blur overlay and cleanup logic
- [x] GitHub Actions package workflow
- [ ] Confirm hook invocation on iOS 15.8.7
- [ ] Verify open and close transition coverage
- [ ] Add persistent user preferences (enable, blur style, intensity, timing)
- [ ] Tune the animation on iPhone 7 and measure performance
- [ ] Publish a tested release

## License

MIT. See [LICENSE](LICENSE).
