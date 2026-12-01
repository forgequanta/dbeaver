# DBeaver on LoongArch64 (Loongnix 25)

This branch adds support for building and running the DBeaver CE standalone
product on Linux/LoongArch64.

## Why the Eclipse version is pinned

The official Eclipse p2 repositories do not contain LoongArch64 native
fragments. The Loongnix distribution ships an Eclipse 4.38 (2025-12) build with
the required fragments:

- `org.eclipse.swt.gtk.linux.loongarch64`
- `org.eclipse.core.filesystem.linux.loongarch64`
- `org.eclipse.equinox.launcher.gtk.linux.loongarch64`
- `org.eclipse.equinox.executable` (contains `bin/gtk/linux/loongarch64/launcher`)

Therefore the LoongArch64 product is built against **Eclipse 2025-12** and
**SWT 3.132**, with **Java 21**. The official DBeaver 26.3.x binaries cannot be
used directly because they are compiled for Java 25 (class file version 69) and
their Eclipse 2026-12 bundles require SWT >= 3.136.

## Native fragments

`tools/loongarch64/make-p2-repo.sh` republishes the native fragments from the
locally installed Eclipse as a p2 repository:

```
~/.cache/dbeaver-loongarch64/p2
```

The root `pom.xml` adds this repository as `repo.p2.loongarch64.url` and adds
`linux/gtk/loongarch64` to the target environments.

## Build

Requirements:

- Loongnix 25 on LoongArch64
- JDK 21 with the HotSpot VM and `lib/ct.sym` (Tycho compiles with `--release 21`)
- Maven 3.9.16+
- Eclipse 4.38 with the LoongArch64 fragments installed (default `/opt/eclipse`)

```bash
tools/loongarch64/build.sh
```

The script:

1. republishes the native fragments with `make-p2-repo.sh`;
2. runs the Tycho build with `-Pproduct-dbeaver-ce,loongarch64`;
3. disables p2 mirrors (`-Declipse.p2.mirrors=false`) and uses a fast Eclipse
   mirror by default.

The product is created in:

```
product/community/target/products/org.jkiss.dbeaver.core.product/linux/gtk/loongarch64/dbeaver
```

## Run

```bash
product/community/target/products/org.jkiss.dbeaver.core.product/linux/gtk/loongarch64/dbeaver/dbeaver
```

Use JDK 21 (the system default on Loongnix 25). The generated `dbeaver.ini`
already sets `-Dosgi.requiredJavaVersion=21` and drops JDK 24+ only VM options.

## Platform-specific modules

The upstream build includes Windows and macOS modules unconditionally. For a
single-OS LoongArch64 build these are moved into OS-activated Maven profiles in
`plugins/pom.xml` and `features/pom.xml`:

- `desktop-windows`: MS Store application, WMI model, Windows SWT helper
- `desktop-macos`: macOS SWT helper
- `windows-features`: MS Store feature

Test features are opt-in with `-Ptest-features`. The standalone CE product does
not include the Git feature, so `build.sh` deselects it with
`-pl '!:org.jkiss.dbeaver.git.feature'` (it requires a bundle that is not part of
the Eclipse 2025-12 target).

## Java source compatibility fixes

A few places used APIs from newer SWT/JFace/GEF versions:

- `SSHTunnelDefaultConfiguratorUI`: use the `String[]` overload of
  `FileDialog.setFilterExtensions`.
- `ShortPathRouting`: iterate over `PointList` by index (older GEF `PointList`
  is not `Iterable`).
- `ApplicationWorkbenchAdvisor`: skip `ImageDescriptor.asDisabledDescriptor`
  (not available in the Eclipse 2025-12 target).

DBeaver's `org.eclipse.equinox.spi` plugin entry was removed because that bundle
is not part of Eclipse 2025-12. It is an optional Service Loader mediator.

## Known limitations

- JDBC drivers that ship platform-specific native libraries (for example DuckDB
  or older SQLite JDBC versions) may not have LoongArch64 binaries. Pure-Java
  drivers work normally.
- Auto-update against the official DBeaver/Eclipse update sites is not expected
  to work because those sites do not contain LoongArch64 SWT fragments.
