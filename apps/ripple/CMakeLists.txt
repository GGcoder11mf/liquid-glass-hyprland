find_package(Qt6 REQUIRED COMPONENTS Sql)
qt_add_executable(rice-ripple main.cpp)
qt_add_qml_module(rice-ripple URI Ripple VERSION 1.0
  SOURCES rip.cpp rip.h blocker.cpp blocker.h
  QML_FILES Root.qml Win.qml Tab.qml Address.qml Start.qml Library.qml Prefs.qml Favicon.qml Depth.qml Commands.qml js/Snip.js js/Topics.js
  RESOURCES js/content.js logo.svg
  IMPORTS QtWebEngine/auto QtWebChannel/auto)
target_include_directories(rice-ripple PRIVATE .)
target_link_libraries(rice-ripple PRIVATE kit kitplugin Qt6::WebEngineQuick Qt6::WebEngineCore Qt6::Sql Qt6::Concurrent)
qt_add_executable(rice-ripple-test EXCLUDE_FROM_ALL test/block_test.cpp blocker.cpp blocker.h)
target_link_libraries(rice-ripple-test PRIVATE Qt6::WebEngineCore)
