#!/usr/bin/env sh
#
# Publishes the LoongArch64 platform fragments of a locally installed Eclipse
# (SWT, core.filesystem and the native launcher) as a p2 repository.
#
# Eclipse's official p2 repositories do not contain the LoongArch64 fragments.
# They are shipped by distributions such as Loongnix as part of their Eclipse
# build, so we republish them and add the resulting repository to the Tycho
# target platform (see repo.p2.loongarch64.url in the root pom.xml).
#
# Usage:
#   tools/loongarch64/make-p2-repo.sh [output-dir]
#
# Environment:
#   ECLIPSE_HOME  Eclipse installation to take the fragments from (default: /opt/eclipse)

set -eu

ECLIPSE_HOME=${ECLIPSE_HOME:-/opt/eclipse}
OUTPUT_DIR=${1:-"$HOME/.cache/dbeaver-loongarch64/p2"}

if [ ! -x "$ECLIPSE_HOME/eclipse" ]; then
    echo "Eclipse installation not found: $ECLIPSE_HOME" >&2
    echo "Set ECLIPSE_HOME to the directory containing the Eclipse executable." >&2
    exit 1
fi

WORK_DIR=$(mktemp -d "${TMPDIR:-/tmp}/dbeaver-loongarch64-p2.XXXXXX")
trap 'rm -rf "$WORK_DIR"' EXIT INT TERM

SOURCE_DIR="$WORK_DIR/source"
mkdir -p "$SOURCE_DIR/plugins" "$SOURCE_DIR/features"

copy_fragment() {
    fragment_id=$1
    found=0
    for fragment in "$ECLIPSE_HOME"/plugins/"$fragment_id"_*; do
        if [ -e "$fragment" ]; then
            cp -a "$fragment" "$SOURCE_DIR/plugins/"
            found=1
        fi
    done
    if [ "$found" -eq 0 ]; then
        echo "Required Eclipse fragment not found: $fragment_id" >&2
        exit 1
    fi
}

copy_fragment org.eclipse.swt.gtk.linux.loongarch64
copy_fragment org.eclipse.core.filesystem.linux.loongarch64
copy_fragment org.eclipse.equinox.launcher.gtk.linux.loongarch64

# The native launcher executable is shipped inside the org.eclipse.equinox.executable
# feature jar (bin/<ws>/<os>/<arch>/launcher). The official feature does not contain
# the LoongArch64 binary, so republish the locally installed feature. Its version is
# bumped so that Tycho prefers it over the one from the official p2 repository.
EXECUTABLE_FEATURE_DIR=$(find "$ECLIPSE_HOME/features" -maxdepth 1 -type d -name 'org.eclipse.equinox.executable_*' | head -n 1)
if [ -z "$EXECUTABLE_FEATURE_DIR" ]; then
    echo "Required Eclipse feature not found: org.eclipse.equinox.executable" >&2
    exit 1
fi

FEATURE_VERSION=$(sed -n 's/^[[:space:]]*version="\([^"]*\)".*/\1/p' "$EXECUTABLE_FEATURE_DIR/feature.xml" | head -n 1)
if [ -z "$FEATURE_VERSION" ]; then
    echo "Unable to determine the version of org.eclipse.equinox.executable" >&2
    exit 1
fi
NEW_FEATURE_VERSION="${FEATURE_VERSION%.*}.v$(date +%Y%m%d)"

EXECUTABLE_FEATURE_COPY="$SOURCE_DIR/features/org.eclipse.equinox.executable_$NEW_FEATURE_VERSION"
cp -a "$EXECUTABLE_FEATURE_DIR" "$EXECUTABLE_FEATURE_COPY"
# Accept any version of the included launcher bundles: the versions shipped by the
# local Eclipse and by the Eclipse release repository may differ.
sed -i.bak 's/^\([[:space:]]*\)version="[^"]*"/\1version="0.0.0"/' "$EXECUTABLE_FEATURE_COPY/feature.xml"
sed -i.bak "0,/^\([[:space:]]*\)version=\"0.0.0\"/s//\1version=\"$NEW_FEATURE_VERSION\"/" "$EXECUTABLE_FEATURE_COPY/feature.xml"
rm -f "$EXECUTABLE_FEATURE_COPY/feature.xml.bak"

rm -rf "$OUTPUT_DIR"
mkdir -p "$OUTPUT_DIR"

echo "Publishing LoongArch64 fragments from $ECLIPSE_HOME to $OUTPUT_DIR"

"$ECLIPSE_HOME/eclipse" \
    -nosplash -consoleLog \
    -data "$WORK_DIR/workspace" \
    -application org.eclipse.equinox.p2.publisher.FeaturesAndBundlesPublisher \
    -metadataRepository "file:$OUTPUT_DIR" \
    -artifactRepository "file:$OUTPUT_DIR" \
    -source "$SOURCE_DIR" \
    -features -bundles -compress -publishArtifacts

echo "LoongArch64 p2 repository is ready: $OUTPUT_DIR"
