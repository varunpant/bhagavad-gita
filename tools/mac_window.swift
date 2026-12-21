// The Mac app's window, for make_appstore_media.py --mac.
//
// Python has no CoreGraphics without PyObjC, and `screencapture -l` wants a
// window number, which nothing on the command line will give. This is the
// smallest thing that does, plus the one input System Events cannot send
// without moving a visible pointer about in AppleScript: a click at a point.
//
//   mac_window window <pid>     -> "<number> <x> <y> <width> <height>", points
//   mac_window click <x> <y>    -> a left click at a screen point
//   mac_window move <x> <y>     -> the pointer to a point, nothing pressed
//   mac_window scroll <x> <y> <lines>
//                               -> the pointer to a point, then a scroll-wheel
//                                  turn there (negative is down the page)
//
// Compiled on demand by the script into the build folder, never committed as a
// binary.

import CoreGraphics
import Foundation

let arguments = CommandLine.arguments
guard arguments.count >= 3 else {
    FileHandle.standardError.write("usage: mac_window window <pid> | click <x> <y> | move <x> <y> | scroll <x> <y> <lines>\n".data(using: .utf8)!)
    exit(2)
}

switch arguments[1] {
case "window":
    let pid = Int32(arguments[2])!
    let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                             kCGNullWindowID) as? [[String: Any]] ?? []
    // Layer 0 is a document window: the menu bar, a toast's panel and the
    // like sit on other layers and belong to the same process.
    for window in windows where (window[kCGWindowOwnerPID as String] as? Int32) == pid
        && (window[kCGWindowLayer as String] as? Int) == 0 {
        let bounds = window[kCGWindowBounds as String] as? [String: CGFloat] ?? [:]
        print(window[kCGWindowNumber as String] ?? 0,
              Int(bounds["X"] ?? 0), Int(bounds["Y"] ?? 0),
              Int(bounds["Width"] ?? 0), Int(bounds["Height"] ?? 0))
        exit(0)
    }
    exit(1)

case "click":
    let point = CGPoint(x: Double(arguments[2])!, y: Double(arguments[3])!)
    for type in [CGEventType.leftMouseDown, .leftMouseUp] {
        CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point,
                mouseButton: .left)?.post(tap: .cghidEventTap)
        usleep(60_000)
    }

case "move":
    // The recording shows the pointer, so between clicks it is put out of
    // the window's way.
    CGEvent(mouseEventSource: nil, mouseType: .mouseMoved,
            mouseCursorPosition: CGPoint(x: Double(arguments[2])!, y: Double(arguments[3])!),
            mouseButton: .left)?.post(tap: .cghidEventTap)

case "scroll":
    // Lines rather than pixels, in small steps, so the page glides rather than
    // jumping, which is how a person turns a trackpad.
    // A wheel turns whatever is under the pointer, so put it on the page first.
    let point = CGPoint(x: Double(arguments[2])!, y: Double(arguments[3])!)
    CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: point,
            mouseButton: .left)?.post(tap: .cghidEventTap)
    usleep(100_000)
    let lines = Int32(arguments[4])!
    for _ in 0 ..< abs(lines) {
        CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 1,
                wheel1: lines < 0 ? -1 : 1, wheel2: 0, wheel3: 0)?.post(tap: .cghidEventTap)
        usleep(40_000)
    }

default:
    exit(2)
}
