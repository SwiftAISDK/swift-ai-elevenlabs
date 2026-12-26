import Foundation
import SwiftAIProvider
import SwiftAIProviderUtilities
import SwiftAITransport

extension ElevenLabsTranscriptionModel {
    public func stream(_ request: StreamingTranscriptionRequest) async throws -> StreamingTranscriptionResult {
        guard ["scribe_v2_realtime", "scribe_v3_live"].contains(modelID) else {
            throw AIError.invalidArgument(argument: "model", message: "'streaming transcription with \(modelID)' functionality not supported.")
        }
        let raw = request.providerOptions["elevenlabs"] ?? .null
        guard raw == .null || raw.objectValue != nil else {
            throw AIError.invalidArgument(argument: "providerOptions.elevenlabs", message: "Expected an object.")
        }
        let options = try elevenLabsValidateTranscriptionProviderOptions(raw.objectValue ?? [:])
        let streaming = options["streaming"]?.objectValue ?? [:]
        if streaming["filterBackgroundAudio"] == true && (streaming["includeTimestamps"] == true || streaming["includeLanguageDetection"] == true) {
            throw AIError.invalidArgument(argument: "providerOptions", message: "providerOptions.elevenlabs.streaming.filterBackgroundAudio cannot be combined with includeTimestamps or includeLanguageDetection")
        }
        if streaming["commitStrategy"] == "turn_prediction" && modelID != "scribe_v3_live" {
            throw AIError.invalidArgument(argument: "providerOptions", message: "providerOptions.elevenlabs.streaming.commitStrategy 'turn_prediction' is not supported by \(modelID). Use 'vad' or 'manual'.")
        }

        let format = request.inputAudioFormat
        let mulaw = format.mediaType.lowercased() == "audio/pcmu"
        let rate = format.sampleRate ?? (mulaw ? 8000 : 16000)
        if mulaw && rate != 8000 {
            throw AIError.invalidArgument(argument: "inputAudioFormat", message: "ElevenLabs only supports audio/pcmu at 8000 Hz")
        }
        guard mulaw || (format.mediaType.lowercased() == "audio/pcm" && [8000, 16000, 22050, 24000, 44100, 48000].contains(rate)) else {
            throw AIError.invalidArgument(argument: "inputAudioFormat", message: "ElevenLabs realtime transcription supports audio/pcm at 8000, 16000, 22050, 24000, 44100, or 48000 Hz, and audio/pcmu at 8000 Hz")
        }
        let language = options["languageCode"]?.stringValue
        let base = try config.http.url(modelID, "/v1/speech-to-text/realtime")
        guard var parts = URLComponents(url: base, resolvingAgainstBaseURL: false) else { throw AIError.invalidURL(config.baseURL) }
        parts.scheme = parts.scheme == "http" ? "ws" : "wss"
        var items = parts.queryItems ?? []
        func set(_ key: String, _ value: String?) {
            guard let value else { return }
            items.removeAll { $0.name == key }
            items.append(.init(name: key, value: value))
        }
        set("model_id", modelID)
        set("audio_format", mulaw ? "ulaw_8000" : "pcm_\(rate)")
        let parameters = [
            ("commitStrategy", "commit_strategy"), ("diarize", "diarize"), ("enableLogging", "enable_logging"),
            ("entityRedactionMode", "entity_redaction_mode"), ("filterBackgroundAudio", "filter_background_audio"),
            ("includeLanguageDetection", "include_language_detection"), ("includeTimestamps", "include_timestamps"),
            ("minSilenceDurationMs", "min_silence_duration_ms"), ("minSpeechDurationMs", "min_speech_duration_ms"),
            ("multilangMode", "multilang_mode"), ("noVerbatim", "no_verbatim"), ("transcriptEdit", "transcript_edit"),
            ("vadSilenceThresholdSecs", "vad_silence_threshold_secs"), ("vadThreshold", "vad_threshold")
        ]
        for (key, name) in parameters {
            if key == "includeTimestamps" && streaming["includeLanguageDetection"] == true {
                set(name, "true")
            } else if let value = streaming[key], value != .null {
                let encoded = try value.stringValue ?? String(decoding: encodeJSONBody(value), as: UTF8.self)
                set(name, encoded)
            }
        }
        set("language_code", language)
        for (key, name) in [("keyterms", "keyterms"), ("secondaryLanguages", "secondary_languages"),
                            ("entityDetection", "entity_detection"), ("entityRedaction", "entity_redaction")] {
            guard let value = streaming[key] else { continue }
            for element in value.arrayValue ?? [value] {
                if let text = element.stringValue { items.append(.init(name: name, value: text)) }
            }
        }
        parts.queryItems = items
        guard let url = parts.url else { throw AIError.invalidURL(config.baseURL) }
        let timestamp = Date()
        let socket: any AIDuplexWebSocketConnection
        do {
            let headers = try await config.http.resolvedHeaders(request.headers)
            socket = try await webSocketTransport.connect(.init(url: url, headers: headers, abortSignal: request.abortSignal))
        } catch {
            request.audio.cancelFromConsumer()
            throw error
        }
        let warnings = ["diarize", "fileFormat", "numSpeakers", "numbersFormat", "secondaryLanguageCodes", "tagAudioEvents", "timestampsGranularity"].compactMap { key -> AIWarning? in
            guard let value = raw[key], value != .null else { return nil }
            var details = "ElevenLabs realtime transcription does not support \(key)."
            if key == "diarize" { details += " Realtime diarization is providerOptions.elevenlabs.streaming.diarize, on the realtime models that support it." }
            if key == "secondaryLanguageCodes" { details = "ElevenLabs realtime transcription reads secondary languages from providerOptions.elevenlabs.streaming.secondaryLanguages." }
            return .init(type: "unsupported", feature: "providerOptions.elevenlabs.\(key)", message: details)
        }
        let pair = AsyncThrowingStream<StreamingTranscriptionPart, Error>.makeStream()
        parts.query = nil
        parts.fragment = nil
        let session = ScribeSession(socket: socket, request: request, output: pair.continuation,
                                    options: streaming, rate: rate, language: language, warnings: warnings,
                                    endpoint: parts.url?.absoluteString)
        pair.continuation.onTermination = { _ in Task { await session.stop() } }
        await session.start()
        return .init(stream: pair.stream, requestMetadata: .init(body: .string(url.absoluteString)),
                     responseMetadata: .init(timestamp: timestamp, modelID: modelID),
                     cancel: { Task { await session.stop() } })
    }
}

private actor ScribeSession {
    typealias Output = AsyncThrowingStream<StreamingTranscriptionPart, Error>.Continuation
    let socket: any AIDuplexWebSocketConnection
    let request: StreamingTranscriptionRequest
    let output: Output
    let options: [String: JSONValue]
    let rate: Int
    let warnings: [AIWarning]
    let endpoint: String?
    var language: String?
    var reader: Task<Void, Never>?
    var writer: Task<Void, Never>?
    var timer: Task<Void, Never>?
    var abortHandler: AIAbortHandlerRegistration?
    var ended = false
    var sessionID: String?
    var texts: [String] = []
    var segments: [TranscriptionSegment] = []
    var metadata: [String: [JSONValue]] = [:]
    var commits = 0
    var unpaired = 0
    var detailed = 0
    var commitsAtEnd: Int?
    var receivedFinal = false
    var deadline: UInt64?
    var includeTimes: Bool { options["includeTimestamps"] == true }
    var detectLanguage: Bool { options["includeLanguageDetection"] == true }
    var needsRedaction: Bool { options["entityRedaction"]?.stringValue != nil || options["entityRedaction"]?.arrayValue?.isEmpty == false }
    var needsEntities: Bool { options["entityDetection"]?.stringValue != nil || options["entityDetection"]?.arrayValue?.isEmpty == false }
    var needsEdit: Bool { options["transcriptEdit"]?.stringValue != nil }

    init(socket: any AIDuplexWebSocketConnection, request: StreamingTranscriptionRequest, output: Output,
         options: [String: JSONValue], rate: Int, language: String?, warnings: [AIWarning], endpoint: String?) {
        self.socket = socket
        self.request = request
        self.output = output
        self.options = options
        self.rate = rate
        self.language = language
        self.warnings = warnings
        self.endpoint = endpoint
    }

    func start() {
        abortHandler = request.abortSignal?.addAbortHandler { reason in
            Task { await self.stop(AIAbortError(reason: reason, reasonName: "AbortError")) }
        }
        reader = Task {
            do {
                for try await event in socket.events {
                    guard !ended else { return }
                    switch event {
                    case .opened: break
                    case let .message(.text(text)):
                        if let raw = try? secureJSONParse(text) { receive(raw) }
                    case .message(.binary): break
                    case let .closed(close):
                        closed(close)
                        return
                    }
                }
                if !ended { closed(nil) }
            } catch { stop(error) }
        }
    }

    func stop(_ error: (any Error)? = nil) {
        guard !ended else { return }
        ended = true
        abortHandler?.cancel()
        timer?.cancel()
        reader?.cancel()
        writer?.cancel()
        request.audio.cancelFromConsumer()
        output.finish(throwing: error)
        Task { await socket.close() }
    }

    private func closed(_ close: AIDuplexWebSocketCloseMetadata?) {
        if receivedFinal { finish(); return }
        let details = [close.map { "code \($0.code)" }, close?.reason].compactMap { $0 }.filter { !$0.isEmpty }
        let suffix = details.isEmpty ? "" : " (\(details.joined(separator: ": ")))"
        stop(AIStreamingTranscriptionError(provider: "elevenlabs", message: "ElevenLabs realtime transcription stream closed before completion\(suffix).", closeMetadata: close))
    }

    private func sendAudio() async {
        do {
            var first = true
            for try await chunk in request.audio {
                guard !ended else { return }
                var message: [String: JSONValue] = [
                    "message_type": "input_audio_chunk", "audio_base_64": .string(chunk.base64EncodedString()),
                    "commit": false, "sample_rate": .number(Double(rate))
                ]
                if first, let previous = options["previousText"]?.stringValue { message["previous_text"] = .string(previous) }
                first = false
                try await socket.send(text: String(decoding: encodeJSONBody(.object(message)), as: UTF8.self))
            }
            guard !ended else { return }
            commitsAtEnd = commits
            let final: JSONValue = ["message_type": "input_audio_chunk", "audio_base_64": "", "commit": true, "sample_rate": .number(Double(rate))]
            try await socket.send(text: String(decoding: encodeJSONBody(final), as: UTF8.self))
        } catch { stop(error) }
    }

    private func receive(_ raw: JSONValue) {
        guard !ended else { return }
        if request.includeRawChunks { output.yield(.raw(raw)) }
        guard let type = raw["message_type"]?.stringValue else { return }
        let text = raw["text"]?.stringValue ?? ""
        let id = "\(sessionID ?? "session"):\(texts.count)"
        let errors = ["auth_error", "chunk_size_exceeded", "commit_throttled", "error", "input_error", "insufficient_audio_activity", "invalid_request", "queue_overflow", "quota_exceeded", "rate_limited", "resource_exhausted", "session_time_limit_exceeded", "transcriber_error", "unaccepted_terms"]
        if errors.contains(type) || raw["error"]?.stringValue != nil {
            if commitsAtEnd != nil && max(commits, detailed) > 0 && ["commit_throttled", "input_error", "insufficient_audio_activity"].contains(type) {
                receivedFinal = true
                scheduleFinish()
            } else {
                let retryable = ["error", "queue_overflow", "rate_limited", "resource_exhausted", "transcriber_error"]
                stop(AIStreamingTranscriptionError(provider: "elevenlabs", code: type,
                    message: raw["error"]?.stringValue ?? "ElevenLabs realtime transcription error",
                    rawValue: raw, url: endpoint, isRetryable: retryable.contains(type)))
            }
            return
        }
        switch type {
        case "session_started":
            guard writer == nil else { return }
            sessionID = raw["session_id"]?.stringValue
            output.yield(.streamStart(warnings: warnings))
            writer = Task { await sendAudio() }
        case "partial_transcript":
            var extra: [String: JSONValue] = [:]
            if let words = raw["words"]?.arrayValue { extra["words"] = .array(words) }
            if let probability = raw["turn_probability"]?.doubleValue { extra["turnProbability"] = .number(probability) }
            output.yield(.transcriptPartial(id: id, text: text, providerMetadata: extra.isEmpty ? [:] : ["elevenlabs": .object(extra)]))
        case "committed_transcript", "final_transcript", "committed_transcript_with_timestamps", "final_transcript_with_timestamps":
            commit(raw, type: type, id: id, text: text.trimmingCharacters(in: .whitespacesAndNewlines))
        case "warning":
            if let warning = raw["warning"]?.stringValue { metadata["warnings", default: []].append(.string(warning)) }
        case "diarized_transcript":
            let words = (raw["words"]?.arrayValue ?? []).map { word -> JSONValue in
                var fields = word.objectValue ?? [:]
                fields.removeValue(forKey: "characters")
                return .object(fields)
            }
            var transcript: [String: JSONValue] = ["text": .string(text), "words": .array(words)]
            transcript["segment_index"] = raw["segment_index"]
            if !text.isEmpty { metadata["diarizedTranscripts", default: []].append(.object(transcript)) }
            if deadline != nil { scheduleFinish() }
        case "speakers_merged":
            guard let from = raw["from_speaker_id"], let to = raw["to_speaker_id"] else { return }
            metadata["diarizedTranscripts"] = metadata["diarizedTranscripts"]?.map { segment in
                var fields = segment.objectValue ?? [:]
                fields["words"] = .array((fields["words"]?.arrayValue ?? []).map { word in
                    guard word["speaker_id"] == from, var fields = word.objectValue else { return word }
                    fields["speaker_id"] = to
                    return .object(fields)
                })
                return .object(fields)
            }
        case "redacted_transcript", "edited_transcript", "committed_transcript_entities":
            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
            let key = type == "redacted_transcript" ? "redactedTranscripts" : type == "edited_transcript" ? "editedTranscripts" : "committedTranscriptEntities"
            let field = type == "committed_transcript_entities" ? "entities" : type == "edited_transcript" ? "edited_text" : "redacted_text"
            let fallback: JSONValue = field == "entities" ? [] : ""
            metadata[key, default: []].append(["text": .string(text), field: raw[field] ?? fallback])
            if deadline != nil { scheduleFinish() }
        default: break
        }
    }

    private func commit(_ raw: JSONValue, type: String, id: String, text: String) {
        let timestamped = type.hasSuffix("_with_timestamps")
        let paired = timestamped && unpaired > 0
        var words: [TranscriptionSegment] = []
        if timestamped {
            detailed += 1
            if paired { unpaired -= 1 }
            language = raw["language_code"]?.stringValue ?? language
            if detectLanguage && !text.isEmpty {
                metadata["committedTranscriptsWithTimestamps", default: []].append(["text": .string(text), "language_code": raw["language_code"] ?? .null])
            }
            if includeTimes {
                words = elevenLabsTranscriptionSegments(from: ["words": .array((raw["words"]?.arrayValue ?? []).filter {
                    $0["start"]?.doubleValue != nil && $0["end"]?.doubleValue != nil
                })])
                segments += words
            }
        } else {
            commits += 1
            unpaired += 1
        }
        if !paired && !text.isEmpty {
            texts.append(text)
            let extra: [String: JSONValue] = raw["segment_index"].map { ["elevenlabs": ["segmentIndex": $0]] } ?? [:]
            output.yield(.transcriptFinal(id: id, text: text, startSecond: words.first?.startSecond, endSecond: words.last?.endSecond, providerMetadata: extra))
        }
        guard let end = commitsAtEnd else { return }
        if timestamped {
            guard detailed > end && detailed >= commits else { return }
        } else {
            guard commits > end else { return }
        }
        receivedFinal = true
        if timestamped || !(includeTimes || detectLanguage) || type == "final_transcript" {
            deadline = DispatchTime.now().uptimeNanoseconds + 5_000_000_000
            scheduleFinish()
        }
    }

    private func scheduleFinish() {
        let now = DispatchTime.now().uptimeNanoseconds
        let limit = deadline ?? now + 5_000_000_000
        deadline = limit
        let last = texts.last
        let count = texts.filter { $0 == last }.count
        let pending = (needsEdit && matching("editedTranscripts", last) < count)
            || (needsEntities && matching("committedTranscriptEntities", last) < count)
            || (needsRedaction && (metadata["redactedTranscripts"]?.count ?? 0) < texts.count)
        let delay = scribeFinishDelay(now: now, deadline: limit, pending: pending, diarized: options["diarize"] == true)
        timer?.cancel()
        timer = Task {
            do { try await Task.sleep(nanoseconds: delay) } catch { return }
            if !Task.isCancelled { finish() }
        }
    }

    private func matching(_ key: String, _ last: String?) -> Int {
        (metadata[key] ?? []).filter { $0["text"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines) == last }.count
    }

    private func finish() {
        guard !ended else { return }
        if needsRedaction && (metadata["redactedTranscripts"]?.count ?? 0) < texts.count {
            stop(AIStreamingTranscriptionError(provider: "elevenlabs", message: "ElevenLabs realtime transcription ended without a redacted transcript for every committed transcript, so the result is not returned unredacted."))
            return
        }
        if detectLanguage { metadata["committedTranscriptsWithTimestamps"] = metadata["committedTranscriptsWithTimestamps"] ?? [] }
        if options["diarize"] == true { metadata["diarizedTranscripts"] = metadata["diarizedTranscripts"] ?? [] }
        if needsEntities { metadata["committedTranscriptEntities"] = metadata["committedTranscriptEntities"] ?? [] }
        if needsEdit { metadata["editedTranscripts"] = metadata["editedTranscripts"] ?? [] }
        if needsRedaction { metadata["redactedTranscripts"] = metadata["redactedTranscripts"] ?? [] }
        var fields = metadata.mapValues(JSONValue.array)
        if let sessionID { fields["sessionId"] = .string(sessionID) }
        output.yield(.finish(.init(text: texts.joined(separator: " "), segments: segments, language: language,
                                  durationInSeconds: segments.last?.endSecond, providerMetadata: fields.isEmpty ? [:] : ["elevenlabs": .object(fields)])))
        stop()
    }
}

/// Follow-ups share the last commit's deadline, even if they arrive within the grace period.
func scribeFinishDelay(now: UInt64, deadline: UInt64, pending: Bool, diarized: Bool) -> UInt64 {
    let remaining = deadline > now ? deadline - now : 0
    return pending || diarized ? remaining : min(remaining, 250_000_000)
}
