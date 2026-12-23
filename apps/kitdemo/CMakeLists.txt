qt_add_executable(kitdemo main.cpp)
qt_add_qml_module(kitdemo URI KitDemo VERSION 1.0 QML_FILES Main.qml)
target_link_libraries(kitdemo PRIVATE kit kitplugin)
