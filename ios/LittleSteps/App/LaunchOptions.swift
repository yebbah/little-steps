import Foundation

/// Development launch arguments (spine AD-19). They are read only in Debug builds: in a Release build
/// every option is off and no argument is looked at.
struct LaunchOptions: Equatable {
    /// `-inMemoryStore`: keep the data store in memory, so a run leaves nothing on the simulator.
    var inMemoryStore = false
    /// `-screen <name>`: open a development screen instead of the tabs. `gallery` is the component gallery and `data` the demo data screen.
    var screen: String?
    /// `-demo-data`: fill an in-memory store with the invented demo Family and show the "Demo data" label.
    var demoData = false

    static let current: LaunchOptions = {
        #if DEBUG
        LaunchOptions(arguments: ProcessInfo.processInfo.arguments)
        #else
        LaunchOptions(arguments: [])
        #endif
    }()

    init(arguments: [String]) {
        #if DEBUG
        inMemoryStore = arguments.contains("-inMemoryStore")
        demoData = arguments.contains("-demo-data")
        if let flag = arguments.firstIndex(of: "-screen"), flag + 1 < arguments.count, !arguments[flag + 1].hasPrefix("-") {
            screen = arguments[flag + 1]
        }
        #endif
    }
}
