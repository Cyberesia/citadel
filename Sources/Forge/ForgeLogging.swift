import Foundation
import os.log

enum ForgeLog {
    static let forge = OSLog(subsystem: "com.citadel.firewall", category: "Forge")
    static let runtime = OSLog(subsystem: "com.citadel.firewall", category: "ForgeRuntime")
    static let models = OSLog(subsystem: "com.citadel.firewall", category: "ForgeModels")
    static let jobs = OSLog(subsystem: "com.citadel.firewall", category: "ForgeJobs")
    static let auteur = OSLog(subsystem: "com.citadel.firewall", category: "ForgeAuteur")
    static let media = OSLog(subsystem: "com.citadel.firewall", category: "ForgeMedia")
    static let editing = OSLog(subsystem: "com.citadel.firewall", category: "ForgeEditing")

    static func info(_ log: OSLog, _ message: String) {
        CitadelLog.info(log, message)
    }

    static func error(_ log: OSLog, _ message: String) {
        CitadelLog.error(log, message)
    }

    static func debug(_ log: OSLog, _ message: String) {
        CitadelLog.debug(log, message)
    }
}
