import Foundation

enum AnalyticsEventName: String, Codable, CaseIterable, Sendable {
    case appOpened = "app_opened"
    case onboardingCompleted = "onboarding_completed"
    case quickAddOpened = "quick_add_opened"
    case quickAddParseSucceeded = "quick_add_parse_succeeded"
    case quickAddParseFailed = "quick_add_parse_failed"
    case recordSaved = "record_saved"
    case recordDeleted = "record_deleted"
    case categoryChangedAfterParse = "category_changed_after_parse"
    case voiceInputStarted = "voice_input_started"
    case voiceInputFinished = "voice_input_finished"
    case ocrStarted = "ocr_started"
    case ocrSucceeded = "ocr_succeeded"
    case ocrFailed = "ocr_failed"
}

struct AnalyticsEvent: Identifiable, Codable, Equatable, Sendable {
    var id: UUID
    var name: AnalyticsEventName
    var payloadJSON: String?
    var createdAt: Date
}

struct AnalyticsService {
    func payloadJSON(from payload: [String: String]) -> String? {
        guard !payload.isEmpty else { return nil }
        guard JSONSerialization.isValidJSONObject(payload),
              let data = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
        else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    func payloadValue(_ value: Bool) -> String {
        value ? "true" : "false"
    }

    func payloadValue(_ value: Int) -> String {
        String(value)
    }

    func payloadValue(_ value: Int64) -> String {
        String(value)
    }

    func payloadValue(_ value: Double) -> String {
        String(format: "%.3f", value)
    }
}
