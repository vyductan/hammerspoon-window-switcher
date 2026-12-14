// Hold ⌘, press Tab <n> times, release ⌘ — like a person doing ⌘Tab(Tab…).
import CoreGraphics
import Foundation

let n = Int(CommandLine.arguments.dropFirst().first ?? "") ?? 1
let src = CGEventSource(stateID: .hidSystemState)

func post(_ code: CGKeyCode, down: Bool, flags: CGEventFlags, modifier: Bool = false) {
  let e = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: down)!
  if modifier { e.type = .flagsChanged }
  e.flags = flags
  e.post(tap: .cghidEventTap)
}

post(55, down: true, flags: .maskCommand, modifier: true)
usleep(20_000)
for _ in 0..<n {
  post(48, down: true, flags: .maskCommand)
  post(48, down: false, flags: .maskCommand)
  usleep(60_000)
}
post(55, down: false, flags: [], modifier: true)
