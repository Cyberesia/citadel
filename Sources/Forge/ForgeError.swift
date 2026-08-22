import Foundation

enum ForgeError: LocalizedError, Equatable, Sendable {
    case modelNotInstalled(String)
    case modelUnavailable(String)
    case incompatibleHardware(String)
    case insufficientMemory(requiredBytes: UInt64, availableBytes: UInt64)
    case corruptedModel(String)
    case downloadFailed(String)
    case inferenceFailed(String)
    case cancelled
    case invalidInput(String)
    case mediaDecodeFailed(String)
    case mediaEncodeFailed(String)
    case persistenceFailed(String)
    case providerUnavailable(String)
    case malformedPlannerOutput(String)
    case insufficientDiskSpace(requiredBytes: UInt64, availableBytes: UInt64)
    case unsupportedTransition(from: String, to: String)
    case runtimeUnavailable(String)
    case schemaMigrationFailed(String)

    var errorDescription: String? {
        switch self {
        case .modelNotInstalled(let name):
            return L10n.forgeErrorModelNotInstalled(name)
        case .modelUnavailable(let name):
            return L10n.forgeErrorModelUnavailable(name)
        case .incompatibleHardware(let name):
            return L10n.forgeErrorIncompatibleHardware(name)
        case .insufficientMemory(let required, let available):
            return L10n.forgeErrorInsufficientMemory(
                ForgeByteFormat.gigabytes(required),
                ForgeByteFormat.gigabytes(available)
            )
        case .corruptedModel(let name):
            return L10n.forgeErrorCorruptedModel(name)
        case .downloadFailed(let detail):
            return L10n.forgeErrorDownloadFailed(detail)
        case .inferenceFailed(let detail):
            return L10n.forgeErrorInferenceFailed(detail)
        case .cancelled:
            return L10n.forgeErrorCancelled
        case .invalidInput(let detail):
            return L10n.forgeErrorInvalidInput(detail)
        case .mediaDecodeFailed(let detail):
            return L10n.forgeErrorMediaDecode(detail)
        case .mediaEncodeFailed(let detail):
            return L10n.forgeErrorMediaEncode(detail)
        case .persistenceFailed(let detail):
            return L10n.forgeErrorPersistence(detail)
        case .providerUnavailable(let name):
            return L10n.forgeErrorProviderUnavailable(name)
        case .malformedPlannerOutput(let detail):
            return L10n.forgeErrorMalformedPlan(detail)
        case .insufficientDiskSpace(let required, let available):
            return L10n.forgeErrorDiskSpace(
                ForgeByteFormat.gigabytes(required),
                ForgeByteFormat.gigabytes(available)
            )
        case .unsupportedTransition(let from, let to):
            return L10n.forgeErrorUnsupportedTransition(from, to)
        case .runtimeUnavailable(let name):
            return L10n.forgeErrorRuntimeUnavailable(name)
        case .schemaMigrationFailed(let detail):
            return L10n.forgeErrorSchemaMigration(detail)
        }
    }

    var recoverySuggestion: String? {
        switch self {
        case .modelNotInstalled:
            return L10n.forgeRecoverInstallModel
        case .runtimeUnavailable, .modelUnavailable:
            return L10n.forgeRecoverChooseAnotherModel
        case .insufficientMemory:
            return L10n.forgeRecoverLowerSettings
        case .cancelled:
            return nil
        default:
            return L10n.forgeRecoverRetry
        }
    }
}

enum ForgeByteFormat {
    static func gigabytes(_ bytes: UInt64) -> String {
        let gb = Double(bytes) / 1_073_741_824.0
        return String(format: "%.1f GB", gb)
    }

    static func bytes(_ value: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: value, countStyle: .file)
    }
}
