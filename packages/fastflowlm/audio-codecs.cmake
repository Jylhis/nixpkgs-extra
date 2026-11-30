include_guard(GLOBAL)
find_package(PkgConfig REQUIRED)
pkg_check_modules(flm_audio REQUIRED IMPORTED_TARGET vorbisfile vorbis ogg opus)

add_library(flm_audio_codecs INTERFACE)
target_link_libraries(flm_audio_codecs INTERFACE PkgConfig::flm_audio)
# opus.pc adds <includedir>/opus, but audio_decoder.cpp includes <opus/...>.
pkg_get_variable(_flm_opus_includedir opus includedir)
target_include_directories(flm_audio_codecs INTERFACE ${_flm_opus_includedir})

get_filename_component(_flm_audio_decoder_src ${CMAKE_CURRENT_LIST_DIR}/../common/audio/audio_decoder.cpp ABSOLUTE)
set_source_files_properties(${_flm_audio_decoder_src} PROPERTIES
    COMPILE_OPTIONS "-fwrapv")
