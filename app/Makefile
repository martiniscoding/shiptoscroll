# Day-to-day commands while there is no Xcode project yet.
.PHONY: build run app clean

build:            ## compile the sources
	swift build

app:              ## compile and wrap the binary in ShipToScroll.app
	./scripts/bundle.sh debug

run: app          ## build the .app and launch it
	@pkill -x ShipToScroll || true
	open .build/ShipToScroll.app

clean:
	rm -rf .build
