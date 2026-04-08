import Foundation

// MARK: - GmailService
// Queries Gmail API to find emails containing meeting discussions and extracts events

final class GmailService {
    static let shared = GmailService()

    private let baseURL = "https://gmail.googleapis.com/gmail/v1/users/me"
    private let nlpService = NLPService.shared
    private let auth = GoogleAuthService.shared

    private init() {}

    // MARK: - Fetch Meeting-Related Emails

    /// Search Gmail for emails that likely contain meeting information
    func fetchMeetingEmails(daysBack: Int = 14) async throws -> [Meeting] {
        let token = try await auth.accessToken()
        let cutoff = Date().addingTimeInterval(Double(-daysBack) * 86400)
        let epochSeconds = Int(cutoff.timeIntervalSince1970)

        // Gmail query for meeting-related emails
        let query = "after:\(epochSeconds) (meeting OR \"let's meet\" OR \"calendar invite\" OR \"zoom\" OR \"teams\" OR \"google meet\" OR \"call\" OR \"schedule\")"
        let encodedQuery = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""

        let listURL = URL(string: "\(baseURL)/messages?q=\(encodedQuery)&maxResults=50")!
        var request = URLRequest(url: listURL)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (listData, _) = try await URLSession.shared.data(for: request)
        let listResponse = try JSONDecoder().decode(GmailMessageList.self, from: listData)

        guard let messages = listResponse.messages else { return [] }

        // Fetch details in parallel (capped at 20 for performance)
        let limitedMessages = Array(messages.prefix(20))
        let meetings = try await withThrowingTaskGroup(of: Meeting?.self) { group in
            for msg in limitedMessages {
                group.addTask {
                    try await self.parseMeetingFromEmail(messageID: msg.id, token: token)
                }
            }
            var results: [Meeting] = []
            for try await meeting in group {
                if let m = meeting { results.append(m) }
            }
            return results
        }

        return meetings.sorted { $0.startDate < $1.startDate }
    }

    // MARK: - Parse Email

    private func parseMeetingFromEmail(messageID: String, token: String) async throws -> Meeting? {
        let msgURL = URL(string: "\(baseURL)/messages/\(messageID)?format=full")!
        var request = URLRequest(url: msgURL)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (data, _) = try await URLSession.shared.data(for: request)
        let message = try JSONDecoder().decode(GmailMessage.self, from: data)

        // Extract headers
        let headers = message.payload.headers
        let subject = headers.first(where: { $0.name == "Subject" })?.value ?? ""
        let from = headers.first(where: { $0.name == "From" })?.value ?? ""
        let dateString = headers.first(where: { $0.name == "Date" })?.value ?? ""

        // Decode body
        let bodyText = decodeEmailBody(message.payload)

        // Use NLP to extract meeting details
        guard let meetingInfo = nlpService.extractMeetingInfo(from: "\(subject)\n\(bodyText)") else {
            return nil
        }

        let sender = parseEmailAddress(from)
        return Meeting(
            title: meetingInfo.title ?? subject,
            startDate: meetingInfo.startDate ?? Date(),
            endDate: meetingInfo.endDate ?? Date().addingTimeInterval(3600),
            location: meetingInfo.location,
            videoLink: meetingInfo.videoLink,
            notes: "From: \(from)\n\n\(bodyText.prefix(500))",
            attendees: [Attendee(name: sender.name, email: sender.email)],
            source: .gmail,
            reminders: ReminderBenchmark.defaults
        )
    }

    // MARK: - Helpers

    private func decodeEmailBody(_ payload: GmailPayload) -> String {
        if let body = payload.body, let data = body.data {
            return decodeBase64URL(data)
        }
        if let parts = payload.parts {
            for part in parts {
                if part.mimeType == "text/plain", let body = part.body, let data = body.data {
                    return decodeBase64URL(data)
                }
            }
        }
        return ""
    }

    private func decodeBase64URL(_ encoded: String) -> String {
        var base64 = encoded
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while base64.count % 4 != 0 { base64 += "=" }
        guard let data = Data(base64Encoded: base64),
              let text = String(data: data, encoding: .utf8) else { return "" }
        return text
    }

    private func parseEmailAddress(_ raw: String) -> (name: String, email: String) {
        // e.g. "John Doe <john@example.com>"
        if let start = raw.firstIndex(of: "<"), let end = raw.firstIndex(of: ">") {
            let email = String(raw[raw.index(after: start)..<end])
            let name = raw[..<start].trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "\""))
            return (name, email)
        }
        return (raw, raw)
    }
}

// MARK: - Gmail API Response Models

private struct GmailMessageList: Decodable {
    let messages: [GmailMessageRef]?
}

private struct GmailMessageRef: Decodable {
    let id: String
}

private struct GmailMessage: Decodable {
    let id: String
    let payload: GmailPayload
}

private struct GmailPayload: Decodable {
    let headers: [GmailHeader]
    let body: GmailBody?
    let parts: [GmailPayload]?
    let mimeType: String?
}

private struct GmailHeader: Decodable {
    let name: String
    let value: String
}

private struct GmailBody: Decodable {
    let data: String?
}
