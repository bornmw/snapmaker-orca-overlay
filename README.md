# snapmaker-orca-overlay

A public Gentoo overlay for the **Snapmaker fork of OrcaSlicer**. The ebuilds build against Gentoo system libraries instead of the bundled AppImage/Flatpak dependencies.

Repository: https://github.com/bornmw/snapmaker-orca-overlay

## Packages

| Package | Upstream source | Notes |
| --- | --- | --- |
| `media-gfx/snapmaker-orcaslicer-2.4.2` | `v2.4.2` | Existing recipe with 19 patches and the original profiles commit. |
| `media-gfx/snapmaker-orcaslicer-2.5.0_beta` | `v2.5.0-beta` | Beta recipe with 21 patches, vendored profiles and U1C engine, and updated build requirements. |
| `media-libs/libnoise-1.0` | — | Companion library required by OrcaSlicer's `find_package(libnoise REQUIRED)`. |

Both Orca ebuilds use `~amd64` and `~arm64` keywords. The `2.5.0_beta` package is a prerelease and sorts before a future final `2.5.0` package.

## Why this overlay exists

Upstream OrcaSlicer issue [#11032](https://github.com/Snapmaker/OrcaSlicer/issues/11032) requests a Gentoo port. The `stuff` overlay contains ebuilds for upstream OrcaSlicer, but the Snapmaker fork has diverged enough that those patches do not apply directly. This overlay carries the compatibility patches needed by the Snapmaker sources.

## Installation

### 1. Register and sync the overlay

The recommended way to register it is with `eselect repository`:

```sh
sudo eselect repository add snapmaker-orca git \
  https://github.com/bornmw/snapmaker-orca-overlay.git
sudo emerge --sync snapmaker-orca
```

`eselect repository add` writes the repository configuration. `emerge --sync` performs the initial local checkout; you do **not** need to run `git clone` yourself.

Alternatively, create `/etc/portage/repos.conf/snapmaker-orca.conf` manually:

```ini
[snapmaker-orca]
location = /var/db/repos/snapmaker-orca
sync-type = git
sync-uri = https://github.com/bornmw/snapmaker-orca-overlay.git
auto-sync = yes
masters = gentoo
```

Change `location` if you want a different local checkout directory. It must be a filesystem path, not a GitHub URL. Then run:

```sh
sudo emerge --sync snapmaker-orca
```

### 2. Accept the `~arch` keywords

For amd64, create `/etc/portage/package.accept_keywords/snapmaker-orca` with:

```text
media-libs/libnoise ~amd64
media-gfx/snapmaker-orcaslicer ~amd64
```

For arm64, use `~arm64` instead. The package atom without a version covers both the 2.4.2 and 2.5.0_beta ebuilds.

### 3. Limit build parallelism

CGAL, OCCT, OpenVDB, and U1C translation units can use several GiB of RAM each. Create `/etc/portage/env/media-gfx/snapmaker-orcaslicer` with a conservative value:

```text
MAKEOPTS="-j3"
```

Adjust this to your available memory. Start with `-j2` or `-j3`; higher values can cause OOM failures on smaller systems.

### 4. Install Orca

Install the version selected by Portage:

```sh
sudo emerge --ask media-gfx/snapmaker-orcaslicer
```

To explicitly install the beta recipe:

```sh
sudo emerge --ask =media-gfx/snapmaker-orcaslicer-2.5.0_beta
```

To explicitly retain 2.4.2:

```sh
sudo emerge --ask =media-gfx/snapmaker-orcaslicer-2.4.2
```

The ebuild requests the `webkit` USE flag on wxGTK and may rebuild that package as needed.

## Recipe differences

| Recipe | Profiles commit | U1C engine commit | Additional requirements |
| --- | --- | --- | --- |
| `2.4.2` | `655b5b7f…` | Not used | Existing system-library dependency set. |
| `2.5.0_beta` | `1d1a3745…` | `d1834ec9…` | `media-libs/assimp` and CMake ≥ 3.24. |

The beta ebuild vendors both submodules as tarballs and patches their CMake sync scripts to avoid requiring Git submodule initialization during a distfile build. It also stages the official Snapmaker Control CLI and Flutter web assets from `snapmaker_control` v1.11.4 with SHA-256 verification, and disables the optional performance-test and U1C test targets. `RESTRICT=strip` is required because stripping the prebuilt CLI breaks it; this also leaves the other package binaries unstripped.

## Patches

Patch files are in `media-gfx/snapmaker-orcaslicer/files/`, with filenames prefixed by the recipe version:

- **2.4.2:** 19 patches.
- **2.5.0_beta:** 21 patches, including rebased Boost.Process, OpenCV, and wxGTK fixes, the CGAL 6.2 border API migration, the `Named_function_parameters` include fix, and U1C tarball handling.

Patches marked `[stuff]` were reused from the `stuff` overlay after checking that they apply; the remaining patches were regenerated or rebased against the Snapmaker sources. The ebuild's `PATCHES` block documents the order and purpose of each patch.

Compatibility areas include:

- Boost 1.91 and Boost.Process 1.86+ APIs.
- CGAL 6 and OCCT 7.8/8.0.
- OpenCV component libraries instead of `opencv_world`.
- GCC 16 and wxGTK 3.2 compatibility.
- Borderless top-bar layout and startup sizing on Linux/Wayland.
- OpenVDB's Gentoo CMake module path.
- Profiles and U1C engine submodule tarballs.

## Validation

### 2.4.2

- All 19 patches apply in order to a fresh `v2.4.2` tree.

### 2.5.0_beta

Validated on the development system with GCC 16.2.1 and CMake 4.3.6:

- All 21 patches apply in ebuild order to `v2.5.0-beta`.
- The ebuild `unpack`, `prepare`, and `configure` phases pass.
- The U1C engine and `libslic3r` compile successfully.
- The full build/install succeeds; `/usr/bin/snapmaker-orca` starts and the main window/top bar render correctly.
- Broader runtime testing, including U1C workflows, is still pending.

## Runtime notes

- Keep `MAKEOPTS` capped because CGAL, OCCT, OpenVDB, and U1C builds are memory-heavy.
- Historical testing noted possible wxWebView start-page crashes with webkit-gtk 2.52.x. This was not revalidated for 2.5.0_beta; if it recurs, try an older webkit-gtk or `WEBKIT_DISABLE_DMABUF_RENDERER=1` where supported.
