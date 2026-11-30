include_guard(GLOBAL)
find_package(PkgConfig REQUIRED)
pkg_check_modules(flm_libjpeg REQUIRED IMPORTED_TARGET libjpeg)
pkg_check_modules(flm_libwebpdecoder REQUIRED IMPORTED_TARGET libwebpdecoder)

add_library(flm_image_codecs INTERFACE)
target_sources(flm_image_codecs INTERFACE ${CMAKE_CURRENT_LIST_DIR}/../include/lodepng/lodepng.cpp)
target_link_libraries(flm_image_codecs INTERFACE PkgConfig::flm_libjpeg PkgConfig::flm_libwebpdecoder)
