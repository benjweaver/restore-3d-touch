#!/bin/sh
# Publishes a tagged release to the package repository at apt.benjweaver.dev
# (github.com/benjweaver/apt): adds the release's rootless .deb, exactly as
# attached to the GitHub release, and refreshes the package's changelog there
# from CHANGELOG.md, then commits and pushes. The repository deploys on push.
#
#   ./scripts/publish-apt.sh v0.1.5            # publish
#   ./scripts/publish-apt.sh --dry-run v0.1.5  # show what would change
#
# Needs gh (signed in, with push access to the repository), git, and Node 24 or
# later, which builds the repository's index to check the package before
# pushing. APT_REPOSITORY names another repository to publish to.
set -eu

usage() {
    echo "Usage: $0 [--dry-run] vX.Y.Z" >&2
    exit 2
}

dry_run=0
if [ "${1:-}" = "--dry-run" ]; then
    dry_run=1
    shift
fi
[ "$#" -eq 1 ] || usage
tag=$1
case "$tag" in
    v[0-9]*) ;;
    *) usage ;;
esac
version=${tag#v}

root=$(cd "$(dirname "$0")/.." && pwd)
repository=${APT_REPOSITORY:-benjweaver/apt}
package_id=$(awk -F': *' '$1 == "Package" { print $2; exit }' "$root/control")

if ! grep -q "^## $version " "$root/CHANGELOG.md"; then
    echo "CHANGELOG.md has no section for $version" >&2
    exit 1
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM

gh release download "$tag" --repo benjweaver/restore-3d-touch \
    --pattern '*_iphoneos-arm64.deb' --dir "$work/release"
set -- "$work"/release/*.deb
if [ "$#" -ne 1 ] || [ ! -f "$1" ]; then
    echo "Release $tag must have exactly one rootless .deb" >&2
    exit 1
fi
deb=$1
name=$(basename "$deb")

# The package must be the one this repository builds, at the tag's version.
if [ "$("$root/scripts/package-field.sh" "$deb" Package)" != "$package_id" ] ||
    [ "$("$root/scripts/package-field.sh" "$deb" Version)" != "$version" ]; then
    echo "$name is not $package_id $version" >&2
    exit 1
fi

gh repo clone "$repository" "$work/apt" -- --quiet
target="$work/apt/debs/$name"
if [ -e "$target" ] && ! cmp -s "$deb" "$target"; then
    echo "$repository already has a different $name; refusing to replace it" >&2
    exit 1
fi
cp "$deb" "$target"

# The changelog there lists released versions only: no Unreleased section and
# no pre-releases.
awk '
    /^## / { keep = ($2 != "Unreleased" && $2 !~ /-/) }
    keep { print }
' "$root/CHANGELOG.md" > "$work/apt/packages/$package_id/changelog.md"

(cd "$work/apt" && node scripts/build.mjs > /dev/null)

cd "$work/apt"
git add debs "packages/$package_id/changelog.md"
if git diff --cached --quiet; then
    echo "$repository already has $name and its changelog; nothing to publish"
    exit 0
fi
git diff --cached --stat
if [ "$dry_run" -eq 1 ]; then
    echo "Dry run: not committing or pushing"
    exit 0
fi
git commit --quiet -m "Add Native 3D Touch $version

The package attached to restore-3d-touch's $tag release, SHA-256
$(shasum -a 256 "$target" | cut -c1-64)."
git push --quiet
echo "Published $name to $repository"
