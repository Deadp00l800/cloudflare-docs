import Foundation
import NaturalLanguage

// MARK: - NLPService
// Uses Apple's NaturalLanguage framework to extract meeting details from text

final class NLPService {
    static let shared = NLPService()
    private init() {}

    // MARK: - Meeting Extraction Result

    struct MeetingInfo {
        var title: String?
        var startDate: Date?
        var endDate: Date?
        var location: String?
        var videoLink: String?
        var attendees: [String]
        var confidence: Double
    }

    // MARK: - Main Extraction

    func extractMeetingInfo(from text: String) -> MeetingInfo? {
        let dates = extractDates(from: text)
        guard !dates.isEmpty else { return nil }

        let title = extractTitle(from: text)
        let location = extractLocation(from: text)
        let videoLink = extractVideoLink(from: text)
        let attendees = extractAttendees(from: text)

        let startDate = dates.first!
        let endDate = dates.count > 1 ? dates[1] : startDate.addingTimeInterval(3600)

        return MeetingInfo(
            title: title,
            startDate: startDate,
            endDate: endDate,
            location: location,
            videoLink: videoLink,
            attendees: attendees,
            confidence: computeConfidence(text: text, dates: dates, videoLink: videoLink)
        )
    }

    // MARK: - Date Extraction

    func extractDates(from text: String) -> [Date] {
        var results: [Date] = []

        // Use NLTagger for date recognition
        let tagger = NLTagger(tagSchemes: [.nameType])
        tagger.string = text
        tagger.setLanguage(.english, range: text.startIndex..<text.endIndex)

        // Pattern-based date extraction using NSDataDetector
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else {
            return results
        }

        let range = NSRange(text.startIndex..., in: text)
        let matches = detector.matches(in: text, options: [], range: range)

        for match in matches {
            if let date = match.date {
                // Filter out past dates older than 7 days
                if date > Date().addingTimeInterval(-7 * 86400) {
                    results.append(date)
                }
            }
        }

        return results.sorted()
    }

    // MARK: - Title Extraction

    private func extractTitle(from text: String) -> String? {
        let patterns = [
            // "Meeting about X", "Call regarding X"
            #"(?:meeting|call|sync|discussion|catch-?up)\s+(?:about|regarding|on|for|re:?)\s+([^\n.]{5,60})"#,
            // "Subject: X"
            #"(?:subject|re|fwd):\s*([^\n]{5,80})"#,
            // First line if short enough
        ]

        for pattern in patterns {
            if let match = text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) {
                let raw = String(text[match])
                // Extract captured group
                if let range = raw.range(of: #"\s([^\n.]{5,60})$"#, options: .regularExpression) {
                    return String(raw[range]).trimmingCharacters(in: .whitespaces)
                }
            }
        }

        // Fallback: first non-empty line
        let firstLine = text.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty && $0.count < 100 }
        return firstLine
    }

    // MARK: - Location Extraction

    private func extractLocation(from text: String) -> String? {
        let patterns = [
            #"(?:location|at|venue|room|conference room|in):\s*([^\n,]{5,80})"#,
            #"(?:located at|meet at|meeting at)\s+([^\n,]{5,80})"#
        ]

        for pattern in patterns {
            if let range = text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) {
                let raw = String(text[range])
                if let loc = raw.components(separatedBy: ":").last?.trimmingCharacters(in: .whitespaces) {
                    return loc
                }
            }
        }

        // NER-based location extraction
        let tagger = NLTagger(tagSchemes: [.nameType])
        tagger.string = text
        var locations: [String] = []
        tagger.enumerateTags(in: text.startIndex..<text.endIndex, unit: .word, scheme: .nameType) { tag, range in
            if tag == .placeName {
                locations.append(String(text[range]))
            }
            return true
        }
        return locations.first
    }

    // MARK: - Video Link Extraction

    func extractVideoLink(from text: String) -> String? {
        let patterns = [
            // Zoom
            #"https?://[a-z0-9-]+\.zoom\.us/[^\s<>\"']+"#,
            // Google Meet
            #"https?://meet\.google\.com/[a-z]{3}-[a-z]{4}-[a-z]{3}"#,
            // Microsoft Teams
            #"https?://teams\.microsoft\.com/[^\s<>\"']+"#,
            // Webex
            #"https?://[a-z0-9-]+\.webex\.com/[^\s<>\"']+"#
        ]

        for pattern in patterns {
            if let range = text.range(of: pattern, options: .regularExpression) {
                return String(text[range])
            }
        }
        return nil
    }

    // MARK: - Attendee Extraction

    private func extractAttendees(from text: String) -> [String] {
        // Extract email addresses
        let emailPattern = #"[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}"#
        var emails: [String] = []

        if let range = text.range(of: emailPattern, options: .regularExpression) {
            var searchRange = range.upperBound..<text.endIndex
            emails.append(String(text[range]))
            while let nextRange = text.range(of: emailPattern, options: .regularExpression, range: searchRange) {
                emails.append(String(text[nextRange]))
                searchRange = nextRange.upperBound..<text.endIndex
            }
        }

        return Array(Set(emails))
    }

    // MARK: - Task Detection

    struct TaskInfo {
        var title: String
        var deadline: Date?
        var estimatedHours: Double
        var priority: Priority
    }

    func extractTaskInfo(from text: String) -> TaskInfo? {
        let title = text.components(separatedBy: "\n").first?.trimmingCharacters(in: .whitespaces) ?? text
        let dates = extractDates(from: text)
        let hours = extractEstimatedHours(from: text)
        let priority = detectPriority(from: text)

        return TaskInfo(
            title: title,
            deadline: dates.first,
            estimatedHours: hours,
            priority: priority
        )
    }

    private func extractEstimatedHours(from text: String) -> Double {
        let patterns = [
            (#"(\d+(?:\.\d+)?)\s*hours?"#, 1.0),
            (#"(\d+(?:\.\d+)?)\s*days?"#, 8.0),
            (#"(\d+(?:\.\d+)?)\s*minutes?"#, 1.0/60.0)
        ]

        for (pattern, multiplier) in patterns {
            if let range = text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) {
                let match = String(text[range])
                let digits = match.components(separatedBy: CharacterSet.decimalDigits.inverted)
                    .joined()
                if let value = Double(digits) {
                    return value * multiplier
                }
            }
        }
        return 1.0  // Default: 1 hour
    }

    private func detectPriority(from text: String) -> Priority {
        let lower = text.lowercased()
        if lower.contains("critical") || lower.contains("urgent") || lower.contains("asap") || lower.contains("immediately") {
            return .critical
        }
        if lower.contains("high priority") || lower.contains("important") || lower.contains("deadline") {
            return .high
        }
        if lower.contains("low priority") || lower.contains("when you get a chance") || lower.contains("optional") {
            return .low
        }
        return .medium
    }

    // MARK: - Confidence

    private func computeConfidence(text: String, dates: [Date], videoLink: String?) -> Double {
        var score = 0.0
        if !dates.isEmpty { score += 0.4 }
        if videoLink != nil { score += 0.3 }
        let lower = text.lowercased()
        let keywords = ["meeting", "call", "sync", "agenda", "invite", "calendar", "zoom", "teams", "meet"]
        let matchCount = keywords.filter { lower.contains($0) }.count
        score += min(0.3, Double(matchCount) * 0.05)
        return score
    }
}
