// Toggle macOS's native ⌘Tab / ⇧⌘Tab / ⌘` app switcher (same private API AltTab uses).
// Usage: symhotkey off | on | status
// The setting lives in WindowServer, so it outlives this process until re-enabled or logout.
import CoreGraphics
import Foundation

@_silgen_name("CGSSetSymbolicHotKeyEnabled")
func CGSSetSymbolicHotKeyEnabled(_ hotKey: Int32, _ isEnabled: Bool) -> Int32

@_silgen_name("CGSIsSymbolicHotKeyEnabled")
func CGSIsSymbolicHotKeyEnabled(_ hotKey: Int32) -> Bool

let commandTab: Int32 = 1
let commandShiftTab: Int32 = 2
let hotKeys = [commandTab, commandShiftTab]

switch CommandLine.arguments.dropFirst().first {
case "off": hotKeys.forEach { _ = CGSSetSymbolicHotKeyEnabled($0, false) }
case "on": hotKeys.forEach { _ = CGSSetSymbolicHotKeyEnabled($0, true) }
case "status": break
default:
  print("usage: symhotkey off|on|status")
  exit(1)
}
print(hotKeys.map { "\($0)=\(CGSIsSymbolicHotKeyEnabled($0) ? "on" : "off")" }.joined(separator: " "))
