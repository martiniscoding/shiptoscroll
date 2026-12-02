# Day-to-day commands while there is no Xcode project yet.
.PHONY: build run app marks shots dash dash-run clean

build:            ## compile the sources
	swift build

app:              ## compile and wrap the binary in ShipToScroll.app
	./scripts/bundle.sh debug

run: app          ## build the .app and launch it
	@pkill -x ShipToScroll || true
	open .build/ShipToScroll.app

marks:            ## render every brand mark to .build/marks.png
	swift build --product MarkSheet
	./.build/debug/MarkSheet .build/marks.png

shots:            ## render each onboarding step to .build/step-N.png
	swift build --product MarkSheet
	@for n in 1 2 3 4 5 6 7; do ./.build/debug/MarkSheet .build/step-$$n.png step $$n; done

dash:             ## render the dashboard to .build/dashboard-RANGE.png
	swift build --product MarkSheet
	@for r in today week month; do ./.build/debug/MarkSheet .build/dashboard-$$r.png dash $$r; done

dash-run: app     ## launch the app straight into the dashboard window
	@pkill -x ShipToScroll || true
	open .build/ShipToScroll.app --args --dashboard

clean:
	rm -rf .build
