import Foundation
import os

/// Logging (spine AD-16). Interpolated values are private by default in `os.Logger`; mark a value
/// `.public` only when it can never hold anything a Caregiver typed or an AI wrote.
enum Log {
    static let subsystem = "app.littlesteps"

    static let app = Logger(subsystem: subsystem, category: "app")
    static let data = Logger(subsystem: subsystem, category: "data")
    static let ai = Logger(subsystem: subsystem, category: "ai")
    static let backup = Logger(subsystem: subsystem, category: "backup")
    static let reminders = Logger(subsystem: subsystem, category: "reminders")
}

/// Free text a Caregiver typed (notes, names, Restrictions). It prints as `[redacted]` in logs, string
/// interpolation and debug output; read `value` only where the text is meant to be shown or stored.
struct CaregiverText: Hashable, Sendable, Codable, CustomStringConvertible, CustomDebugStringConvertible {
    let value: String

    init(_ value: String) { self.value = value }

    var description: String { "[redacted]" }
    var debugDescription: String { "[redacted]" }
}

/// Text written by the on-device model. Same rule as `CaregiverText`.
struct AIText: Hashable, Sendable, Codable, CustomStringConvertible, CustomDebugStringConvertible {
    let value: String

    init(_ value: String) { self.value = value }

    var description: String { "[redacted]" }
    var debugDescription: String { "[redacted]" }
}

extension CaregiverText: CustomReflectable {
    var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }
}

extension AIText: CustomReflectable {
    var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }
}
