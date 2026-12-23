CXXFLAGS ?= -O2
CXXFLAGS += -shared -fPIC -std=c++2b -Wno-c++11-narrowing
INCLUDES = `pkg-config --cflags pixman-1 libdrm hyprland libinput libudev wayland-server xkbcommon`
all: ../liquidglass.so
../liquidglass.so: main.cpp cursor.hpp edges.hpp alone.hpp sizes.hpp typing.hpp sticky.hpp requests.hpp
	$(CXX) $(CXXFLAGS) --no-gnu-unique $(INCLUDES) main.cpp -o $@.new && mv $@.new $@      # a new file: the running desktop keeps the old one mapped
