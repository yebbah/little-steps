import Foundation

/// Development launch arguments (spine AD-19). They are read only in Debug builds: in a Release build
/// every option is off and no argument is looked at.
struct LaunchOptions: Equatable {
    /// `-inMemoryStore`: keep the data store in memory, so a run leaves nothing on the simulator.
    var inMemoryStore = false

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
        #endif
    }
}
