import AppKit
import Foundation

let appURL = URL(fileURLWithPath: CommandLine.arguments[1]).standardizedFileURL
let config = NSWorkspace.OpenConfiguration()
config.createsNewApplicationInstance = true
config.activates = false
config.arguments = ["-restore", "NO", "-defaultFolder", appURL.deletingLastPathComponent().path]
let start = ProcessInfo.processInfo.systemUptime
var launched: NSRunningApplication?
var problem: Error?
NSWorkspace.shared.openApplication(at: appURL, configuration: config) { app, error in
    launched = app
    problem = error
}
let timeout = Date(timeIntervalSinceNow: 20)
while Date() < timeout && problem == nil && launched?.isFinishedLaunching != true {
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
}
guard let instance = launched, instance.bundleURL?.standardizedFileURL.path == appURL.path,
    instance.isFinishedLaunching && !instance.isTerminated
else {
    if let app = launched { app.terminate() }
    print("Launch check failed.", problem?.localizedDescription ?? "Timeout or incorrect bundle.")
    exit(1)
}
print("QDIR_RELEASE launched_s=\(ProcessInfo.processInfo.systemUptime-start) bundle=\(appURL.path)")
instance.terminate()
