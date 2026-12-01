#!/usr/bin/env sh
#
# Builds the DBeaver CE standalone product for LoongArch64.
#
# Requirements:
#   - Linux/LoongArch64 (tested on Loongnix 25)
#   - JDK 21 with the HotSpot server VM. The JDK used for compilation must contain
#     lib/ct.sym (Tycho compiles with --release 21).
#   - Maven 3.9.16+
#   - An Eclipse installation containing the LoongArch64 native fragments
#     (SWT, core.filesystem and the equinox launcher), e.g. the Loongnix Eclipse 4.38.
#
# Usage:
#   tools/loongarch64/build.sh
#
# Environment:
#   JAVA_HOME     JDK 21 to build with (default: /usr/lib/jvm/java-21-openjdk-loong64)
#   MVN           Maven executable (default: mvn)
#   ECLIPSE_HOME  Eclipse installation to take native fragments from (default: /opt/eclipse)
#   ECLIPSE_P2    Eclipse release repository (default: TUNA mirror of 2025-12)

set -eu

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
REPO_ROOT=$(cd "$SCRIPT_DIR/../.." && pwd)

JAVA_HOME=${JAVA_HOME:-/usr/lib/jvm/java-21-openjdk-loong64}
ECLIPSE_P2=${ECLIPSE_P2:-https://mirrors.tuna.tsinghua.edu.cn/eclipse/releases/2025-12/202512101000/}

# The Loongnix JDK 21 package does not ship lib/ct.sym, which is required by
# javac --release. Prefer a prepared JDK that has it.
if [ ! -f "$JAVA_HOME/lib/ct.sym" ] && [ -f "$HOME/opt/jdk21/lib/ct.sym" ]; then
    JAVA_HOME="$HOME/opt/jdk21"
fi
export JAVA_HOME
export PATH="$JAVA_HOME/bin:$PATH"

if [ ! -x "$JAVA_HOME/bin/java" ]; then
    echo "JDK 21 not found at $JAVA_HOME" >&2
    exit 1
fi
if [ ! -f "$JAVA_HOME/lib/ct.sym" ]; then
    echo "Warning: $JAVA_HOME/lib/ct.sym is missing; Tycho may fail to compile with --release 21." >&2
    echo "         Use a full JDK 21 package or copy ct.sym from one." >&2
fi

if [ -z "${MVN:-}" ]; then
    if command -v mvn >/dev/null 2>&1; then
        MVN=mvn
    elif [ -x "$REPO_ROOT/../dbeaver-common/mvnw" ]; then
        MVN="$REPO_ROOT/../dbeaver-common/mvnw"
    else
        echo "Maven not found. Set MVN to the Maven executable." >&2
        exit 1
    fi
fi

"$SCRIPT_DIR/make-p2-repo.sh"

"$MVN" -B -f "$REPO_ROOT/product/aggregate/pom.xml" -T1C \
    -Pproduct-dbeaver-ce,loongarch64 \
    -pl '!:org.jkiss.dbeaver.git.feature' \
    -DskipTests -Dmaven.test.skip=true \
    -Declipse.p2.mirrors=false -Dtycho.disableP2Mirrors=true \
    -Drepo.p2.eclipse.url="$ECLIPSE_P2" \
    -Djava.version=21 -Djava.version.runtime=21 \
    package "$@"

echo
echo "Product:"
echo "  $REPO_ROOT/product/community/target/products/org.jkiss.dbeaver.core.product/linux/gtk/loongarch64/dbeaver"
