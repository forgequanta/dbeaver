#!/usr/bin/env sh
#
# Packages the built DBeaver CE standalone product as a Debian package.
#
# The product must have been built first with tools/loongarch64/build.sh.
#
# Usage:
#   tools/loongarch64/make-deb.sh [output-directory]

set -eu

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
REPO_ROOT=$(cd "$SCRIPT_DIR/../.." && pwd)
PRODUCT="$REPO_ROOT/product/community/target/products/org.jkiss.dbeaver.core.product/linux/gtk/loongarch64/dbeaver"
VERSION=26.3.1
PACKAGE=dbeaver-ce
ARCH=$(dpkg --print-architecture)
OUTPUT_DIR=${1:-"$REPO_ROOT/product/community/target"}

if [ ! -x "$PRODUCT/dbeaver" ]; then
    echo "Built product not found: $PRODUCT" >&2
    echo "Run tools/loongarch64/build.sh first." >&2
    exit 1
fi

WORK_DIR=$(mktemp -d "${TMPDIR:-/tmp}/dbeaver-deb.XXXXXX")
trap 'rm -rf "$WORK_DIR"' EXIT INT TERM

PKG_ROOT="$WORK_DIR/$PACKAGE"
mkdir -p "$PKG_ROOT/DEBIAN" \
         "$PKG_ROOT/opt" \
         "$PKG_ROOT/usr/bin" \
         "$PKG_ROOT/usr/share/applications" \
         "$PKG_ROOT/usr/share/icons/hicolor/256x256/apps"

cp -a "$PRODUCT" "$PKG_ROOT/opt/dbeaver"
rm -f "$PKG_ROOT/opt/dbeaver/configuration/"*.log
rm -rf "$PKG_ROOT/opt/dbeaver/configuration/org.eclipse.core.runtime/.manager"

# Runtime launcher: force the Loongnix JDK 21 instead of the bundled x86_64 JRE.
cat > "$PKG_ROOT/usr/bin/dbeaver" <<'EOF'
#!/bin/sh
JAVA_HOME=${DBEAVER_JAVA_HOME:-/usr/lib/jvm/java-21-openjdk-loong64}
if [ -x "$JAVA_HOME/bin/java" ]; then
    export JAVA_HOME
    PATH="$JAVA_HOME/bin:$PATH"
    export PATH
fi
exec /opt/dbeaver/dbeaver "$@"
EOF
chmod 755 "$PKG_ROOT/usr/bin/dbeaver"

cp "$REPO_ROOT/product/community/icons/dbeaver.png" \
   "$PKG_ROOT/usr/share/icons/hicolor/256x256/apps/dbeaver.png"

cat > "$PKG_ROOT/usr/share/applications/dbeaver-ce.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=DBeaver CE
GenericName=Database Manager
Comment=Universal Database Manager
Exec=/usr/bin/dbeaver %F
Icon=dbeaver
Terminal=false
Categories=Development;Database;
StartupWMClass=DBeaver
EOF

SIZE_KB=$(du -sk "$PKG_ROOT" | cut -f 1)

cat > "$PKG_ROOT/DEBIAN/control" <<EOF
Package: $PACKAGE
Version: $VERSION
Section: database
Priority: optional
Architecture: $ARCH
Installed-Size: $SIZE_KB
Depends: openjdk-21-jre-headless | default-jre-headless, libgtk-3-0t64 | libgtk-3-0, libsecret-1-0, libwebkit2gtk-4.1-0 | libwebkit2gtk-4.0-0
Maintainer: LoongArch64 port <local@localhost>
Homepage: https://dbeaver.io
Description: DBeaver Community Edition
 Universal Database Manager.
 .
 This package is a LoongArch64 port built against Eclipse 2025-12 and SWT 3.132.
EOF

cat > "$PKG_ROOT/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database -q || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -q -t /usr/share/icons/hicolor || true
fi
exit 0
EOF
chmod 755 "$PKG_ROOT/DEBIAN/postinst"

cat > "$PKG_ROOT/DEBIAN/postrm" <<'EOF'
#!/bin/sh
set -e
if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database -q || true
fi
exit 0
EOF
chmod 755 "$PKG_ROOT/DEBIAN/postrm"

mkdir -p "$OUTPUT_DIR"
DEB="$OUTPUT_DIR/${PACKAGE}_${VERSION}_${ARCH}.deb"
dpkg-deb --root-owner-group -Zxz --build "$PKG_ROOT" "$DEB"

echo "Package created: $DEB"
