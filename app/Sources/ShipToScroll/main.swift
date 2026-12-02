// The whole app lives in ShipToScrollKit; this just starts it.
//
// SwiftPM builds the kit as a separate module, so it has to be imported.
// The Xcode project compiles both folders into one module, where importing
// it would be an error, hence the condition. SwiftPM defines SWIFT_PACKAGE.
#if SWIFT_PACKAGE
import ShipToScrollKit
#endif

ShipToScrollApp.main()
