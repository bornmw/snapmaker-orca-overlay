# snapmaker-orca-overlay — Snapmaker-Orca for Gentoo

A Gentoo overlay providing a versioned ebuild for the
**Snapmaker fork of OrcaSlicer** (`media-gfx/snapmaker-orcaslicer`), built
against Gentoo system libraries rather than the bundled AppImage/Flatpak deps.

## Packages

- `media-gfx/snapmaker-orcaslicer-2.4.2` — the Snapmaker/OrcaSlicer fork (v2.4.2
  tag), compiled against system Boost/CGAL/OCCT/OpenCV/OpenVDB/wxGTK/etc.
- `media-libs/libnoise-1.0` — companion library (not in ::gentoo); OrcaSlicer
  `find_package(libnoise REQUIRED)` needs it.

## Why this exists

Upstream OrcaSlicer issue #11032 requests a Gentoo port. The `stuff` overlay
has ebuilds for *upstream* OrcaSlicer, but the Snapmaker fork has diverged
hard (705 commits ahead / 3921 behind vs upstream v2.4.2), so those ebuilds
don't apply directly. This overlay rebases the needed patches onto the fork.

## Install

```sh
# 1. Register the overlay (pick one):
#    a) eselect-repo (recommended; keeps the overlay in sync on `emerge --sync`):
sudo eselect repository add snapmaker-orca git \
    https://github.com/bornmw/snapmaker-orca-overlay.git
#    b) manual repos.conf entry (no eselect-repo):
sudo tee /etc/portage/repos.conf/snapmaker-orca.conf <<'EOF'
[snapmaker-orca]
location = /var/db/repos/snapmaker-orca
sync-type = git
sync-uri = https://github.com/bornmw/snapmaker-orca-overlay.git
auto-sync = yes
masters = gentoo
EOF
#    Both methods only write the config above. Now CLONE the overlay into
#    /var/db/repos/snapmaker-orca (this is the step that actually fetches it):
sudo emerge --sync snapmaker-orca

# 2. Accept keywords for the overlay's ~arch packages:
sudo tee -a /etc/portage/package.accept_keywords/snapmaker-orca <<'EOF'
media-libs/libnoise ~amd64
media-gfx/snapmaker-orcaslicer ~amd64
EOF

# 3. Cap parallelism (CGAL/OCCT/OpenVDB TUs use several GiB RAM each).
#    On a 14 GB box, -j3 or -j4 is safe; higher may OOM.
sudo mkdir -p /etc/portage/env/media-gfx
sudo tee /etc/portage/env/media-gfx/snapmaker-orcaslicer <<'EOF'
MAKEOPTS="-j3"
EOF

# 4. Emerge (will rebuild wxGTK with the webkit USE flag as needed):
sudo emerge --ask media-gfx/snapmaker-orcaslicer
```

## Patches (13, in files/)

Rebased onto the fork; per-patch provenance is noted inline in the ebuild's
`PATCHES` block. Patches marked `[stuff]` are reused from the stuff
overlay's `orcaslicer-2.4.2-r3` after confirming they apply cleanly to this
tree; the rest were regenerated against the fork's actual sources.

Key fixes vs. upstream-2.4.2 assumptions:
- **Boost 1.91**: `io_service`→`io_context`, member `post()`→free function,
  `reset()`→`restart()`, drop header-only `system` component, explicit
  `deadline_timer.hpp`/`directory.hpp` includes.
- **Boost.Process 1.86+**: pin v1 API (`BOOST_PROCESS_VERSION=1`).
- **CGAL 6 / OCCT 7.8 / OpenCV**: AABB_traits_3 rename, TKDESTEP merge,
  split OpenCV components.
- **Profiles submodule**: vendored as a tarball; the fork's configure-time
  `git submodule` sync is patched to skip git when profiles are present.
- **OpenVDB**: must use Gentoo's `FindOpenVDB.cmake` (the fork's bundled one
  is outdated for OpenEXR 3.x) via `-DOPENVDB_FIND_MODULE_PATH`.

## Verification status

- All 13 patches apply cleanly in order to a fresh v2.4.2 tree.
- CMake configure resolves every dependency against system + prefix libs.
- `libslic3r` (core library) compiles 284/284 with zero errors headlessly.
- GUI (`libslic3r_gui`) requires wxGTK built with `webkit` USE — the ebuild
  triggers that rebuild on real emerge.

## Known runtime notes (from issue #11032)

- webkit-gtk 2.52.x has been reported segfaulting the wxWebView start page
  (2.50.x fine). If the start page is blank/crashes, try masking webkit-gtk to
  an older slot or setting `WEBKIT_DISABLE_DMABUF_RENDERER=1` (NVIDIA).
- CGAL/OCCT/OpenVDB translation units are RAM-hungry; keep MAKEOPTS capped.