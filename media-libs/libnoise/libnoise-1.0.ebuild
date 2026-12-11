# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit cmake

DESCRIPTION="libnoise noise-generation library as used by OrcaSlicer/Snapmaker-Orca"
HOMEPAGE="https://github.com/SoftFever/Orca-deps-libnoise"
SRC_URI="https://github.com/SoftFever/Orca-deps-libnoise/archive/refs/tags/${PV}.tar.gz -> ${P}.tar.gz"

LICENSE="ZLIB"
SLOT="0"
KEYWORDS="~amd64 ~arm64"
IUSE=""

RDEPEND=""
DEPEND=""

# Upstream's CMakeLists only defines a static target (libnoise_static) and
# installs its public headers under include/libnoise/. OrcaSlicer's
# cmake/modules/Findlibnoise.cmake looks for libnoise/noise.h plus a
# libnoise[_static] library, so the static+PIC layout below satisfies it.
# Built with POSITION_INDEPENDENT_CODE so it can be linked into a PIE binary.
S="${WORKDIR}/Orca-deps-libnoise-${PV}"

src_configure() {
	local mycmakeargs=(
		-DCMAKE_POSITION_INDEPENDENT_CODE=ON
		-DBUILD_SHARED_LIBS=OFF
	)
	cmake_src_configure
}