cmake_minimum_required(VERSION 3.21)
project(macrice_apps VERSION 1.0 LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
endif()
find_package(Qt6 6.8 REQUIRED COMPONENTS Quick QuickControls2 Network DBus Concurrent Svg Multimedia WebEngineQuick WebChannel)
find_package(KF6SyntaxHighlighting REQUIRED)
qt_standard_project_setup(REQUIRES 6.8)
add_compile_options(-O2)

# Kit: theme, controls and system glue shared by both apps
set_source_files_properties(kit/Theme.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_library(kit STATIC kit/os.cpp kit/os.h)
qt_add_qml_module(kit URI Kit VERSION 1.0
  QML_FILES kit/Theme.qml kit/Txt.qml kit/Sym.qml kit/Hover.qml kit/IconBtn.qml kit/Btn.qml kit/Toggle.qml kit/Field.qml
            kit/Menu.qml kit/MenuBody.qml kit/Sheet.qml kit/Lights.qml kit/AppWindow.qml kit/Bar.qml kit/Segmented.qml kit/Tip.qml kit/Slide.qml kit/Glass.qml kit/SideLens.qml kit/ControlGlass.qml kit/Check.qml kit/Group.qml)
set_source_files_properties(../shell/shaders/control.frag.qsb PROPERTIES QT_RESOURCE_ALIAS control.frag.qsb)
set_source_files_properties(../shell/shaders/sidelens.frag.qsb PROPERTIES QT_RESOURCE_ALIAS sidelens.frag.qsb)
set_source_files_properties(../shell/shaders/light.frag.qsb PROPERTIES QT_RESOURCE_ALIAS light.frag.qsb)
qt_target_qml_sources(kit RESOURCES ../shell/shaders/control.frag.qsb ../shell/shaders/sidelens.frag.qsb ../shell/shaders/light.frag.qsb)
target_include_directories(kit PUBLIC kit)
target_link_libraries(kit PUBLIC Qt6::Quick Qt6::QuickControls2 Qt6::Network Qt6::DBus)

# every folder with a CMakeLists.txt is an app
set(APPS "cove;ripple;suite;keys;kitdemo" CACHE STRING "which apps to build")
foreach(app ${APPS})
  if(EXISTS ${CMAKE_CURRENT_SOURCE_DIR}/${app}/CMakeLists.txt)
    add_subdirectory(${app})
  endif()
endforeach()
