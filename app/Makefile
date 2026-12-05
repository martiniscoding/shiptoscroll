# The app is built by the Xcode project. The Swift package builds the same
# sources for `swift test` and for the MarkSheet dev tool, which is why both
# exist side by side.
#
# Xcode lives in /Applications but the command line still points at the
# Command Line Tools, so DEVELOPER_DIR picks it per command. Run
# `sudo xcode-select -s /Applications/Xcode.app` once to make it the default
# and this becomes unnecessary.
export DEVELOPER_DIR ?= /Applications/Xcode.app/Contents/Developer

PROJECT = ShipToScroll.xcodeproj
SCHEME  = ShipToScroll
DERIVED = .build/xcode

.PHONY: build run dash-run release open test marks shots dash clean

build:            ## build the app with Xcode
	xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration Debug \
		-derivedDataPath $(DERIVED) build

run: build        ## build and launch it
	@pkill -x ShipToScroll || true
	open $(DERIVED)/Build/Products/Debug/ShipToScroll.app

dash-run: build   ## launch straight into the dashboard, skipping onboarding
	@pkill -x ShipToScroll || true
	open $(DERIVED)/Build/Products/Debug/ShipToScroll.app --args --dashboard

release:          ## build the Release configuration
	xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration Release \
		-derivedDataPath $(DERIVED) build

open:             ## open the project in Xcode
	open $(PROJECT)

test:             ## run the package's unit tests
	@# XCTest lives in Xcode, not the Command Line Tools, so point swift at it
	@# without changing the machine's global xcode-select.
	DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test

marks:            ## render every brand mark to .build/marks.png
	swift build --product MarkSheet
	./.build/debug/MarkSheet .build/marks.png

shots:            ## render each onboarding step to .build/step-N.png
	swift build --product MarkSheet
	@for n in 1 2 3 4 5 6 7; do ./.build/debug/MarkSheet .build/step-$$n.png step $$n; done

dash:             ## render the dashboard to .build/dashboard.png
	swift build --product MarkSheet
	./.build/debug/MarkSheet .build/dashboard.png dash week

clean:
	rm -rf .build
