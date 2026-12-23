qt_add_executable(rice-cove main.cpp)
qt_add_qml_module(rice-cove URI Cove VERSION 1.0
  SOURCES entry.cpp entry.h dirmodel.cpp dirmodel.h ops.cpp ops.h fs.cpp fs.h tags.cpp tags.h trash.cpp trash.h thumbs.cpp thumbs.h portal.cpp portal.h
  QML_FILES Root.qml Browser.qml Pane.qml IconView.qml RowsView.qml ColumnsView.qml GalleryView.qml ViewMouse.qml Preview.qml QuickLook.qml SidePreview.qml
            Sidebar.qml PathBar.qml JobsPanel.qml InfoSheet.qml CustomizeSheet.qml RenameSheet.qml OpenWithSheet.qml SettingsSheet.qml FileIcon.qml NameLabel.qml RenameGuard.qml Scroll.qml Picker.qml SearchBar.qml
  RESOURCES folder.frag.qsb)
target_include_directories(rice-cove PRIVATE .)
target_link_libraries(rice-cove PRIVATE kit kitplugin Qt6::Concurrent Qt6::Svg Qt6::Multimedia Qt6::DBus)
# optional: keeps a file dialog attached to the window that asked for it
find_package(KF6WindowSystem QUIET)
if(KF6WindowSystem_FOUND)
  target_link_libraries(rice-cove PRIVATE KF6::WindowSystem)
  target_compile_definitions(rice-cove PRIVATE HAVE_KWINDOWSYSTEM)
endif()
qt_add_executable(rice-cove-test EXCLUDE_FROM_ALL test/ops_test.cpp ops.cpp ops.h entry.cpp tags.cpp tags.h trash.cpp)
target_include_directories(rice-cove-test PRIVATE .)
target_link_libraries(rice-cove-test PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick)
qt_add_executable(rice-cove-search-test EXCLUDE_FROM_ALL test/search_test.cpp dirmodel.cpp dirmodel.h entry.cpp tags.cpp tags.h trash.cpp)
target_include_directories(rice-cove-search-test PRIVATE .)
target_link_libraries(rice-cove-search-test PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick Qt6::Concurrent)
