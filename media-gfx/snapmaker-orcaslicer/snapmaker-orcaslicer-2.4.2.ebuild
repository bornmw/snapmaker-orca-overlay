# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

WX_GTK_VER="3.2-gtk3"

inherit check-reqs cmake flag-o-matic multiprocessing toolchain-funcs wxwidgets xdg

# The fork's top-level project requires CMake 3.13 and sets its own policy
# floor; ignore old declarations in unused deps/ trees.
CMAKE_QA_COMPAT_SKIP=1

DESCRIPTION="Snapmaker fork of OrcaSlicer (PrusaSlicer/Bambu Studio lineage) for FFF/FDM 3D printers"
HOMEPAGE="https://snapmaker.com/
	https://github.com/Snapmaker/OrcaSlicer"

# Versioned source tarball of the fork tag, plus the Snapmaker printer-profiles
# submodule vendored at the commit the superproject pins (655b5b7f). The fork's
# CMake syncs those profiles into resources/ at configure time via a git
# submodule; we ship them as a tarball and patch the sync script to skip git.
MY_PN="OrcaSlicer"
PROFILES_COMMIT="655b5b7f1711d1aa64d5fd00e061ba76514b0e4c"
SRC_URI="
	https://github.com/Snapmaker/OrcaSlicer/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz
	https://github.com/Snapmaker/snapmaker-profiles/archive/${PROFILES_COMMIT}.tar.gz -> snapmaker-profiles-${PROFILES_COMMIT}.tar.gz
"

S="${WORKDIR}/${MY_PN}-${PV}"

LICENSE="AGPL-3 Apache-2.0 Boost-1.0 BSD GPL-2 LGPL-2.1+ LGPL-3 MIT MPL-2.0"
SLOT="0"
KEYWORDS="~amd64 ~arm64"
IUSE="test"
RESTRICT="!test? ( test )"

# Patch set rebased onto the Snapmaker fork (which diverged from upstream
# OrcaSlicer 2.4.2). Patches marked [stuff] are reused from the stuff overlay's
# orcaslicer-2.4.2-r3 after confirming they apply cleanly to this tree; the
# rest were regenerated against the fork's actual sources.
PATCHES=(
	# Profiles submodule: vendor as tarball, skip git operations at configure.
	"${FILESDIR}/${PN}-2.4.2-profiles-tarball.patch"
	# Boost 1.91: drop header-only "system" from COMPONENTS; io_service ->
	# io_context (types in .cpp+.hpp); member post() -> free boost::asio::post();
	# io_context::reset() -> restart(); explicit <boost/asio/deadline_timer.hpp>
	# and <boost/filesystem/directory.hpp> where no longer pulled transitively.
	"${FILESDIR}/${PN}-2.4.2-boost-1.91-compat.patch"
	# Boost.Process 1.86+ defaults to v2; fork uses the v1 API (child, ipstream,
	# std_err redirection). Pin BOOST_PROCESS_VERSION=1 + <boost/process/v1.hpp>. [stuff]
	"${FILESDIR}/${PN}-2.4.2-boost-process-v1.patch"
	# Same Boost.Process v1 pin for ConnectionProcessManager.cpp (the stuff patch
	# missed this file), plus <boost/asio/buffer.hpp> and replacing the removed
	# asio::buffer_cast with static_cast<...>(buffer.data().data()).
	"${FILESDIR}/${PN}-2.4.2-connection-process-manager-v1.patch"
	# Boost 1.91 asio: resolver::iterator removed (use results_type::iterator);
	# basic_waitable_timer::cancel() no longer takes an error_code.
	"${FILESDIR}/${PN}-2.4.2-gateway-service-asio.patch"
	# Boost 1.91 asio: resolver::results_type no longer derives from
	# basic_resolver_iterator, so endpoints->endpoint() is inaccessible; use
	# endpoints.begin()->endpoint().
	"${FILESDIR}/${PN}-2.4.2-tcpconsole-resolver.patch"
	# CGAL 6.x: AABB_traits_3 rename + border.h no longer transitive. [stuff]
	"${FILESDIR}/${PN}-2.4.2-cgal-6.patch"
	"${FILESDIR}/${PN}-2.4.2-cgal-6.2-border.patch"
	# OCCT 7.8: merged the per-format STEP modules into TKDESTEP.
	"${FILESDIR}/${PN}-2.4.2-occt-7.8-tkdestep.patch"
	# OCCT 7.8/8.0: dropped transitive includes + NCollection_Utf8Iter typedef. [stuff]
	"${FILESDIR}/${PN}-2.4.2-occt-8.patch"
	# OpenCV: fork links opencv_world which Gentoo's opencv does not build.
	"${FILESDIR}/${PN}-2.4.2-opencv-no-world.patch"
	# System wxGTK enables runtime asserts (AppImage builds them out); the
	# modal assert dialog wedges startup. Install a no-op handler. [stuff]
	"${FILESDIR}/${PN}-2.4.2-wx-noop-assert-handler.patch"
	# Link X11/webkit2gtk outside Flatpak (native build needs it too).
	"${FILESDIR}/${PN}-2.4.2-link-webkit2gtk.patch"
	# Guard optional GStreamer audio-sink property across versions.
	"${FILESDIR}/${PN}-2.4.2-mediactrl-audio-sink-guard.patch"
	# Only link Wayland libs when all three are present.
	"${FILESDIR}/${PN}-2.4.2-optional-wayland.patch"
	# 3D-mouse (SpaceNav) support links libspnav; accept the shared lib. [stuff]
	"${FILESDIR}/${PN}-2.4.2-spnav-shared.patch"
	# GCC 16 + wxGTK 3.2: Choice::set_values has both std::vector<std::string>
	# and wxArrayString overloads, and wxArrayString has a templated
	# initializer_list ctor, so set_values({ str }) is ambiguous. Use an
	# explicit std::vector<std::string> to disambiguate.
	"${FILESDIR}/${PN}-2.4.2-set-values-ambiguity.patch"
	# Borderless top bar: BBLTopbar::Init() sizes the toolbar once from
	# parent->GetClientSize() at construction, which is degenerate before the
	# window is shown/configured by the WM. The right-hand min/max/close buttons
	# (added after stretch spacers) are then laid out against the wrong width and
	# wxAuiToolBar::OnPaint silently skips them (break, not continue). Re-sync the
	# toolbar width on every frame resize so the buttons appear correctly.
	"${FILESDIR}/${PN}-2.4.2-topbar-width.patch"
	# Startup size race: on Linux/GTK the main frame is first mapped at its
	# minimum size and only grows towards the requested size in small steps as
	# content loads, so under a Wayland compositor (wayfire) it settles at a
	# random intermediate size. Re-assert the intended size once, shortly after
	# startup, so the window opens at a consistent size.
	"${FILESDIR}/${PN}-2.4.2-startup-size-settle.patch"
)

# Dependencies mapped from the fork's find_package()/pkg_check_modules() calls:
#   Boost, cereal, CGAL, CURL, DBus, Eigen3, EXPAT, Freetype, GLEW, glfw3,
#   GTK, JPEG, libnoise, NLopt, OpenCASCADE, OpenCV, OpenGL, OpenSSL, OpenVDB,
#   PNG, TBB, wxWidgets, X11, ZLIB, gstreamer-1.0, gstreamer-base-1.0,
#   libsecret-1, webkit2gtk-4.1.
# (Libssh2 and Sentry are not required by this fork.)
# nanosvg, qhull, clipper, nlohmann_json, eigen and expat are also vendored in
# deps_src/ and built as bundled fallbacks; eigen/expat are listed because the
# fork prefers the system copies (find_package is tried first).
# libnoise is not in ::gentoo, so it ships as a companion package in this
# overlay (media-libs/libnoise).
RDEPEND="
	dev-libs/boost:=[nls]
	dev-cpp/tbb:=
	dev-libs/cereal
	dev-cpp/eigen:=
	dev-libs/expat
	dev-libs/gmp:=
	dev-libs/mpfr:=
	dev-libs/openssl:=
	dev-libs/libspnav
	media-libs/libnoise
	media-libs/opencv:=[jpeg,png]
	media-libs/glew
	media-libs/glfw
	virtual/jpeg:0=
	media-libs/libpng:0=
	media-libs/freetype:2
	media-gfx/openvdb:=
	sci-libs/nlopt
	sci-libs/opencascade:=
	sci-mathematics/cgal:=
	sys-apps/dbus
	sys-libs/zlib:=
	virtual/opengl
	x11-libs/gtk+:3
	x11-libs/libX11
	x11-libs/pango
	x11-libs/wxGTK:${WX_GTK_VER}=[X,curl,gstreamer,keyring,opengl,webkit]
	dev-libs/glib:2
	app-crypt/libsecret
	media-libs/gstreamer:1.0
	media-libs/gst-plugins-base:1.0
	net-libs/webkit-gtk:4.1
"
DEPEND="${RDEPEND}"
BDEPEND="
	sys-devel/gettext
	virtual/pkgconfig
"

# CGAL/OCCT/Eigen translation units are RAM-hungry (several GiB each). Cap
# parallelism to avoid OOM on smaller boxes.
pkg_pretend() {
	if [[ ${MERGE_TYPE} != binary ]]; then
		local jobs
		jobs=$(makeopts_jobs)
		local CHECKREQS_DISK_BUILD="12G"
		local CHECKREQS_MEMORY="$((jobs * 4 + 2))G"
		check-reqs_pkg_pretend
		if (( jobs > 4 )); then
			ewarn "MAKEOPTS=\"-j${jobs}\" instantiates many heavy CGAL/OCCT/Eigen"
			ewarn "translation units in parallel. If cc1plus is OOM-killed, drop"
			ewarn "to -j4 via /etc/portage/env/media-gfx/${PN}."
		fi
	fi
}

pkg_setup() {
	if [[ ${MERGE_TYPE} != binary ]]; then
		local jobs
		jobs=$(makeopts_jobs)
		local CHECKREQS_DISK_BUILD="12G"
		local CHECKREQS_MEMORY="$((jobs * 4 + 2))G"
		check-reqs_pkg_setup
	fi
}

src_prepare() {
	# LTO trips -Werror=odr on the fork's TUs; strip it.
	filter-lto
	cmake_src_prepare

	# Vendor the printer profiles where the fork's sync script expects them.
	# (The tarball extracts to snapmaker-profiles-<commit>/.)
	local profiles_dir="${WORKDIR}/snapmaker-profiles-${PROFILES_COMMIT}"
	if [[ -d ${profiles_dir} ]]; then
		mkdir -p "${S}/submodules/Profiles"
		cp -a "${profiles_dir}/." "${S}/submodules/Profiles/" || die
	fi
}

src_configure() {
	CMAKE_BUILD_TYPE="Release"

	setup-wxwidgets

	local mycmakeargs=(
		-DBUILD_TESTS=$(usex test)
		-DORCA_TOOLS=ON
		-DSLIC3R_FHS=ON
		-DSLIC3R_GTK=3
		-DSLIC3R_GUI=ON
		-DSLIC3R_PCH=OFF
		-DSLIC3R_STATIC=OFF
		-DOPENVDB_FIND_MODULE_PATH="/usr/$(get_libdir)/cmake/OpenVDB"
		# Export the compilation database so we can batch-discover API-compat
		# errors with `g++ -fsyntax-only` over all sources instead of finding
		# them one full rebuild at a time. See README "Development iteration".
		-DCMAKE_EXPORT_COMPILE_COMMANDS=ON
		-Wno-dev
	)

	cmake_src_configure
}

src_install() {
	cmake_src_install

	# Relocate the fork's FHS-violating /usr/LICENSE.txt if present.
	if [[ -f ${ED}/usr/LICENSE.txt ]]; then
		dodir /usr/share/doc/${PF}
		mv "${ED}/usr/LICENSE.txt" "${ED}/usr/share/doc/${PF}/LICENSE.txt" || die
	fi
}

pkg_postinst() {
	xdg_pkg_postinst
}