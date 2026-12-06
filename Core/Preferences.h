#ifndef RESTORE_3D_TOUCH_PREFERENCES_H
#define RESTORE_3D_TOUCH_PREFERENCES_H

#include <CoreFoundation/CoreFoundation.h>

// One list of preference names for the tweak and the Settings bundle. The
// Settings plists in Preferences/Resources name the same keys and must match.
#define D3TPreferencesDomain CFSTR("dev.benjweaver.native3dtouch.preferences")
#define D3TPreferencesChangedNotification CFSTR("dev.benjweaver.native3dtouch.preferences/changed")

#define D3TKeyEnabled CFSTR("Enabled")
#define D3TKeySensitivity CFSTR("Sensitivity")
#define D3TKeyMenusEnabled CFSTR("MenusEnabled")
#define D3TKeyHapticTouchFallback CFSTR("HapticTouchFallback")
#define D3TKeyHomeScreenEnabled CFSTR("HomeScreenEnabled")
#define D3TKeyKeyboardTrackpadEnabled CFSTR("KeyboardTrackpadEnabled")
#define D3TKeyControlCenterEnabled CFSTR("ControlCenterEnabled")
#define D3TKeyNotificationsEnabled CFSTR("NotificationsEnabled")
#define D3TKeyLockScreenEnabled CFSTR("LockScreenEnabled")
#define D3TKeyNativeHapticsEnabled CFSTR("NativeHapticsEnabled")
#define D3TKeyDiagnosticLogging CFSTR("DiagnosticLogging")
#define D3TKeyExcludedApplications CFSTR("ExcludedApplications")
// Development only, with no Settings switch: enables the tweak inside the
// separate Pressure Diagnostic app. Set it with `defaults write` on the device.
#define D3TKeyDiagnosticEnabled CFSTR("DiagnosticEnabled")

// Keys written by 0.1.0 and earlier. The tweak still reads the first two when
// MenusEnabled is absent; Reset to Defaults clears all three.
#define D3TLegacyKeyUIKitMenusEnabled CFSTR("UIKitMenusEnabled")
#define D3TLegacyKeyPeekPopEnabled CFSTR("PeekPopEnabled")
#define D3TLegacyKeySafariOnly CFSTR("SafariOnly")

#endif
