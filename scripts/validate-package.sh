#!/bin/sh
set -eu

rollback_package=false
if [ "${1:-}" = --rollback ]; then
    rollback_package=true
    shift
fi
if [ "$#" -ne 1 ]; then
    echo "Usage: $0 [--rollback] package.deb" >&2
    exit 2
fi

package=$(cd -- "$(dirname -- "$1")" && pwd)/$(basename -- "$1")
if [ ! -f "$package" ]; then
    echo "Package not found: $package" >&2
    exit 1
fi

for tool in ar tar xz plutil lipo strings rg awk sips; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "Required tool not found: $tool" >&2
        exit 1
    fi
done

temporary_directory=$(mktemp -d "${TMPDIR:-/tmp}/restore3dtouch-package.XXXXXX")
trap 'rm -rf "$temporary_directory"' EXIT HUP INT TERM
mkdir "$temporary_directory/control" "$temporary_directory/data"

members=$(ar t "$package")
printf '%s\n' "$members" | rg -qx 'debian-binary' || {
    echo "Missing debian-binary member" >&2
    exit 1
}
printf '%s\n' "$members" | rg -qx 'control\.tar\.gz' || {
    echo "Missing control.tar.gz member" >&2
    exit 1
}

ar p "$package" control.tar.gz | tar -xz -C "$temporary_directory/control"
data_member=$(printf '%s\n' "$members" | rg '^data\.tar\.(gz|xz|lzma|bz2|zst)$' | head -n 1 || true)
if [ -z "$data_member" ]; then
    echo "No supported data.tar archive member found" >&2
    exit 1
fi
case "$data_member" in
    data.tar.gz)
        ar p "$package" "$data_member" | tar -xz -C "$temporary_directory/data"
        ;;
    data.tar.xz)
        ar p "$package" "$data_member" | xz -dc | tar -xf - -C "$temporary_directory/data"
        ;;
    data.tar.lzma)
        ar p "$package" "$data_member" | xz --format=lzma -dc | tar -xf - -C "$temporary_directory/data"
        ;;
    data.tar.bz2)
        ar p "$package" "$data_member" | tar -xj -C "$temporary_directory/data"
        ;;
    data.tar.zst)
        if ! command -v zstd >/dev/null 2>&1; then
            echo "zstd is required to inspect this package" >&2
            exit 1
        fi
        ar p "$package" "$data_member" | zstd -dc | tar -xf - -C "$temporary_directory/data"
        ;;
esac

control_file="$temporary_directory/control/control"
if [ ! -f "$control_file" ]; then
    echo "Missing Debian control file" >&2
    exit 1
fi
field() {
    awk -F ': ' -v key="$1" '$1 == key { print substr($0, length(key) + 3); exit }' "$control_file"
}
package_id=$(field Package)
version=$(field Version)
architecture=$(field Architecture)
[ "$package_id" = "org.restore3dtouch.native" ] || {
    echo "Unexpected Package field: ${package_id:-missing}" >&2
    exit 1
}
[ -n "$version" ] || { echo "Missing Version field" >&2; exit 1; }
[ "$architecture" = "iphoneos-arm64" ] || {
    echo "Unexpected Architecture field: ${architecture:-missing}" >&2
    exit 1
}

data_root="$temporary_directory/data"
tweak="$data_root/var/jb/Library/MobileSubstrate/DynamicLibraries/Restore3DTouch.dylib"
[ -f "$tweak" ] || { echo "Missing rootless tweak dylib" >&2; exit 1; }
[ -f "$data_root/var/jb/Library/MobileSubstrate/DynamicLibraries/Restore3DTouch.plist" ] || {
    echo "Missing tweak filter plist" >&2
    exit 1
}
[ -f "$data_root/var/jb/Library/PreferenceLoader/Preferences/Restore3DTouch.plist" ] || {
    echo "Missing PreferenceLoader entry" >&2
    exit 1
}
preference_bundle="$data_root/var/jb/Library/PreferenceBundles/Restore3DTouchPrefs.bundle"
[ -f "$preference_bundle/Info.plist" ] && [ -f "$preference_bundle/Root.plist" ] || {
    echo "Missing preference bundle metadata" >&2
    exit 1
}
if [ "$rollback_package" = false ]; then
    preference_entry="$data_root/var/jb/Library/PreferenceLoader/Preferences/Restore3DTouch.plist"
    entry_icon=$(plutil -extract entry.icon raw "$preference_entry")
    [ "$entry_icon" = "icon.png" ] || {
        echo "Unexpected PreferenceLoader icon: ${entry_icon:-missing}" >&2
        exit 1
    }
    for icon_spec in 'icon.png:29' 'icon@2x.png:58' 'icon@3x.png:87'; do
        icon_name=${icon_spec%%:*}
        icon_size=${icon_spec##*:}
        icon_path="$preference_bundle/$icon_name"
        [ -f "$icon_path" ] || { echo "Missing Settings icon: $icon_name" >&2; exit 1; }
        width=$(sips -g pixelWidth "$icon_path" | awk '/pixelWidth:/ { print $2 }')
        height=$(sips -g pixelHeight "$icon_path" | awk '/pixelHeight:/ { print $2 }')
        alpha=$(sips -g hasAlpha "$icon_path" | awk '/hasAlpha:/ { print $2 }')
        [ "$width:$height:$alpha" = "$icon_size:$icon_size:yes" ] || {
            echo "Unexpected Settings icon properties for $icon_name: $width x $height, alpha $alpha" >&2
            exit 1
        }
    done
fi

for plist in \
    "$data_root/var/jb/Library/MobileSubstrate/DynamicLibraries/Restore3DTouch.plist" \
    "$data_root/var/jb/Library/PreferenceLoader/Preferences/Restore3DTouch.plist" \
    "$preference_bundle/Info.plist" \
    "$preference_bundle/Root.plist"; do
    plutil -lint "$plist" >/dev/null || {
        echo "Invalid plist: ${plist#"$data_root"/}" >&2
        exit 1
    }
done

architectures=$(lipo -archs "$tweak")
case " $architectures " in *" arm64 "*) ;; *) echo "Tweak lacks arm64: $architectures" >&2; exit 1 ;; esac
case " $architectures " in *" arm64e "*) ;; *) echo "Tweak lacks arm64e: $architectures" >&2; exit 1 ;; esac

preference_architectures=$(lipo -archs "$preference_bundle/Restore3DTouchPrefs")
case " $preference_architectures " in *" arm64e "*) ;;
    *) echo "Preference bundle lacks arm64e: $preference_architectures" >&2; exit 1 ;;
esac

if strings "$tweak" | rg -q 'D3THomeAnimation|D3THomePortal|D3TIconPortal'; then
    echo "Removed Home Screen animation implementation symbols remain in the package" >&2
    exit 1
fi

echo "Package validation passed: $package_id $version ($architecture; $architectures)"
