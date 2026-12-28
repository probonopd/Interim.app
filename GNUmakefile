# Copyright (c) 2026 Simon Peter
# SPDX-License-Identifier: BSD-2-Clause
#
# Builds Interim.app around the unchanged upstream emulator in Interim/.

# sudo drops GNUSTEP_MAKEFILES.
ifeq ($(GNUSTEP_MAKEFILES),)
GNUSTEP_MAKEFILES := $(shell gnustep-config --variable=GNUSTEP_MAKEFILES 2>/dev/null)
endif
ifeq ($(GNUSTEP_MAKEFILES),)
GNUSTEP_MAKEFILES := /System/Library/Makefiles
endif
export GNUSTEP_MAKEFILES
GNUSTEP_INSTALLATION_DOMAIN = SYSTEM

include $(GNUSTEP_MAKEFILES)/common.make

ifeq ($(wildcard Interim/cpp/common.mk),)
$(error The Interim submodule is empty. Run: git submodule update --init)
endif

UPSTREAM := Interim/cpp
UPSTREAM_SOURCES := $(shell find $(UPSTREAM)/Interim $(UPSTREAM)/InterimShared \
  $(UPSTREAM)/InterimPlatform $(UPSTREAM)/InterimHost -name '*.cpp' | LC_ALL=C sort)

APP_NAME = Interim
Interim_OBJC_FILES = main.m Sources/IMHelpText.m Sources/IMResources.m \
	Sources/IMSetupPanel.m Sources/IMPreferences.m Sources/IMLauncher.m \
	Sources/IMArt.m Sources/IMShelfView.m Sources/IMScene.m Sources/IMSceneView.m \
	Sources/IMScreenView.m Sources/IMMachineWindow.m Sources/IMAppController.m \
	Sources/IMMenus.m Sources/IMCRT.m
Interim_OBJCC_FILES = Sources/IMCatalogue.mm Sources/IMEmulation.mm \
	Sources/IMKeyMap.mm Sources/IMAudio.mm
Interim_CC_FILES = $(UPSTREAM_SOURCES)
Interim_RESOURCE_FILES = Icons/Interim.png Help Art
Interim_GUI_LIBS = -lz -lstdc++ -lpthread -ldispatch
ifeq ($(shell uname -s),Linux)
Interim_GUI_LIBS += -lasound
endif

EMULATOR_INCLUDES := -I$(UPSTREAM)/Interim -I$(UPSTREAM)/InterimShared \
  -I$(UPSTREAM)/InterimPlatform -I$(UPSTREAM)/InterimHost
# Upstream's own warning flags, so that it builds as its makers build it.
# Its makers also optimize across files at link time; without that the
# emulator needs about three times the CPU.
ADDITIONAL_CPPFLAGS += -ISources -DC_CODE $(EMULATOR_INCLUDES)
ADDITIONAL_CCFLAGS += -std=c++17 -Wall -O2 -flto
ADDITIONAL_LDFLAGS += -flto
ADDITIONAL_OBJCFLAGS += -fobjc-arc -Wall -O2
ADDITIONAL_OBJCCFLAGS += -fobjc-arc -std=c++17 -Wall -O2

include $(GNUSTEP_MAKEFILES)/application.make

# Upstream's scripts, help texts and run files, which the app copies into the
# user's Library to download and build the disks there. ROMs and disks are
# never part of this.
BUNDLE_UPSTREAM = Interim.app/Resources/Upstream
after-all::
	rm -rf $(BUNDLE_UPSTREAM)
	$(MKDIRS) $(BUNDLE_UPSTREAM)/resources $(BUNDLE_UPSTREAM)/cpp
	cp -a fetch-some.sh Sources.txt Interim/tools Interim/*.sh Interim/LICENSE Interim/THIRD-PARTY-NOTICES.md \
	  $(BUNDLE_UPSTREAM)/
	cp -a Interim/resources/MANIFEST.sha256 Interim/resources/runs Interim/resources/rooms \
	  Interim/resources/help Interim/resources/screenshots $(BUNDLE_UPSTREAM)/resources/
	cp -a Interim/cpp/common.mk Interim/cpp/warning-flags.rsp Interim/cpp/Interim \
	  Interim/cpp/InterimShared Interim/cpp/InterimPlatform Interim/cpp/InterimHost \
	  Interim/cpp/InterimTools $(BUNDLE_UPSTREAM)/cpp/
	# The copy in the Library is renewed when upstream or our files change.
	{ git -C Interim rev-parse HEAD 2>/dev/null || date +%s; cat fetch-some.sh Sources.txt | cksum; } > $(BUNDLE_UPSTREAM)/VERSION

check:: all
	gnustep-tests Tests
	# gnustep-tests finds no .mm files by itself.
	for test in Tests/Unit/*.mm; do gnustep-tests $$test || exit 1; done
