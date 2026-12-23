# The essential apps in one binary. rice-calculator, rice-notes… are links to rice-suite; the name picks the app.
# QtMultimedia and QtPdf are only loaded by the apps that import them.
qt_add_executable(rice-suite main.cpp calc.cpp calc.h suite.cpp suite.h textdoc.cpp textdoc.h notes.cpp notes.h clock.cpp clock.h
  calendar.cpp calendar.h picture.cpp picture.h sysmon.cpp sysmon.h media.cpp media.h)
set(Q qml/Plotter.qml qml/Frame.qml qml/SideRow.qml qml/ScrollBar.qml qml/FilePicker.qml qml/Ask.qml qml/TabStrip.qml
      qml/Editor.qml qml/EditorTab.qml qml/Notes.qml qml/Calculator.qml qml/Converter.qml qml/Clock.qml qml/Ring.qml
      qml/Calendar.qml qml/EventSheet.qml qml/When.js qml/Preview.qml qml/PdfPane.qml qml/PdfPages.qml qml/Player.qml qml/Monitor.qml qml/Memos.qml qml/DrawPad.qml)
foreach(f ${Q})
  get_filename_component(n ${f} NAME)
  set_source_files_properties(${f} PROPERTIES QT_RESOURCE_ALIAS ${n})
endforeach()
qt_add_qml_module(rice-suite URI Suite VERSION 1.0 QML_FILES ${Q})
target_link_libraries(rice-suite PRIVATE kit kitplugin Qt6::Concurrent KF6::SyntaxHighlighting)
