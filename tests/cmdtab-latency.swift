// Tap ⌘Tab once and time, from the ⌘ release, when
//   front: the target app becomes frontmost (keystrokes go to it from here on)
//   space: the active Space changes (the slide has landed)
// Usage: cmdtab-latency <expectedAppName> [trials]   — run from a window whose MRU next is that app,
// it ⌘Tabs back and forth, so it measures both directions.
import Cocoa

@_silgen_name("CGSMainConnectionID") func CGSMainConnectionID() -> Int32
@_silgen_name("CGSGetActiveSpace") func CGSGetActiveSpace(_ cid: Int32) -> UInt64

func now() -> Double { Double(DispatchTime.now().uptimeNanoseconds) / 1e6 }
let src = CGEventSource(stateID: .hidSystemState)
func post(_ code: CGKeyCode, down: Bool, flags: CGEventFlags, modifier: Bool = false) {
  let e = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: down)!
  if modifier { e.type = .flagsChanged }
  e.flags = flags
  e.post(tap: .cghidEventTap)
}

let cid = CGSMainConnectionID()
let trials = Int(CommandLine.arguments.dropFirst(2).first ?? "") ?? 4
func front() -> String { NSWorkspace.shared.frontmostApplication?.localizedName ?? "?" }
func fmt(_ d: Double?) -> String { d.map { String(format: "%4.0f ms", $0) } ?? "  none " }

for t in 1...trials {
  let space0 = CGSGetActiveSpace(cid), app0 = front()
  post(55, down: true, flags: .maskCommand, modifier: true)
  usleep(20_000)
  post(48, down: true, flags: .maskCommand)
  post(48, down: false, flags: .maskCommand)
  usleep(40_000)
  post(55, down: false, flags: [], modifier: true)
  let tUp = now()
  var dFront: Double?, dSpace: Double?, app1 = app0
  while now() - tUp < 3000 && (dFront == nil || dSpace == nil) {
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.002))
    let f = front()
    if dFront == nil && f != app0 { dFront = now() - tUp; app1 = f }
    if dSpace == nil && CGSGetActiveSpace(cid) != space0 { dSpace = now() - tUp }
  }
  print("trial \(t): \(app0) → \(app1)   front \(fmt(dFront))   space \(fmt(dSpace))")
  sleep(2)
}
