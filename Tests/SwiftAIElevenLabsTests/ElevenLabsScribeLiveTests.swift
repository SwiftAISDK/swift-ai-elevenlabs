import Foundation
import SwiftAIProvider
import SwiftAITransport
import Testing
@testable import SwiftAIElevenLabs

private func scribe(_ model: String = "scribe_v2_realtime") throws -> (any StreamingTranscriptionModel, WeeklySpeechSocketTransport) {
    let transport = WeeklySpeechSocketTransport()
    var settings = ElevenLabsProviderSettings(apiKey: "test-api-key", headers: ["Custom-Provider-Header": "provider-value"])
    settings.webSocketTransport = transport
    return (try ElevenLabsProvider(configuration: settings).streamingTranscriptionModel(model), transport)
}

private func startScribe(_ socket: WeeklySpeechSocket, expected: Int = 1) async throws {
    socket.open()
    try socket.receive(["message_type": "session_started", "session_id": "session-1", "config": [:]])
    let sent = await weeklySpeechWait { socket.sent.count == expected }
    try #require(sent)
}

@Test func scribeMapsAudioAndPairsCommitsWithTimestamps() async throws {
    let (model, transport) = try scribe()
    let result = try await model.stream(.init(
        audio: .chunks([Data([1, 2, 3]), Data([4, 5, 6])]),
        inputAudioFormat: .init(mediaType: "audio/pcm", sampleRate: 16000),
        providerOptions: ["elevenlabs": ["languageCode": "en", "streaming": [
            "commitStrategy": "manual", "enableLogging": false, "includeLanguageDetection": true,
            "includeTimestamps": true, "keyterms": ["Vercel", "AI SDK"], "minSilenceDurationMs": 200,
            "minSpeechDurationMs": 150, "noVerbatim": true, "previousText": "Earlier context",
            "secondaryLanguages": ["es", "fr"], "vadSilenceThresholdSecs": 1.2, "vadThreshold": 0.5
        ]]], headers: ["Custom-Request-Header": "request-value"]))
    let request = try #require(transport.requests.first)
    #expect(request.url.host == "api.elevenlabs.io")
    #expect(request.url.scheme == "wss")
    #expect(request.url.path == "/v1/speech-to-text/realtime")
    let query = try #require(URLComponents(url: request.url, resolvingAgainstBaseURL: false)?.queryItems)
    let params = Dictionary(grouping: query, by: \.name).mapValues { $0.compactMap(\.value) }
    #expect(params == [
        "model_id": ["scribe_v2_realtime"], "audio_format": ["pcm_16000"], "commit_strategy": ["manual"],
        "enable_logging": ["false"], "include_language_detection": ["true"], "include_timestamps": ["true"],
        "keyterms": ["Vercel", "AI SDK"], "language_code": ["en"], "min_silence_duration_ms": ["200"],
        "min_speech_duration_ms": ["150"], "no_verbatim": ["true"], "secondary_languages": ["es", "fr"],
        "vad_silence_threshold_secs": ["1.2"], "vad_threshold": ["0.5"]
    ])
    let headers = Dictionary(uniqueKeysWithValues: request.headers.map { ($0.key.lowercased(), $0.value) })
    #expect(headers["xi-api-key"] == "test-api-key")
    #expect(headers["custom-provider-header"] == "provider-value")
    #expect(headers["custom-request-header"] == "request-value")
    #expect(result.requestMetadata.body == .string(request.url.absoluteString))
    #expect(result.responseMetadata.modelID == "scribe_v2_realtime")
    let socket = transport.socket
    try await startScribe(socket, expected: 3)
    #expect(socket.sent == [
        ["message_type": "input_audio_chunk", "audio_base_64": "AQID", "commit": false, "sample_rate": 16000, "previous_text": "Earlier context"],
        ["message_type": "input_audio_chunk", "audio_base_64": "BAUG", "commit": false, "sample_rate": 16000],
        ["message_type": "input_audio_chunk", "audio_base_64": "", "commit": true, "sample_rate": 16000]
    ])
    try socket.receive(["message_type": "partial_transcript", "text": "Hello wor"])
    try socket.receive(["message_type": "committed_transcript", "text": "Hello world."])
    try socket.receive(["message_type": "committed_transcript_with_timestamps", "text": "Hello world.", "language_code": "en", "words": [
        ["text": "Hello", "start": 0, "end": 0.4, "type": "word"],
        ["text": " ", "start": 0.4, "end": 0.45, "type": "spacing"],
        ["text": "world.", "start": 0.45, "end": 0.9, "type": "word"]
    ]])
    var parts: [StreamingTranscriptionPart] = []
    for try await part in result.stream { parts.append(part) }
    #expect(parts == [
        .streamStart(warnings: []),
        .transcriptPartial(id: "session-1:0", text: "Hello wor"),
        .transcriptFinal(id: "session-1:0", text: "Hello world."),
        .finish(.init(text: "Hello world.", segments: [
            .init(text: "Hello", startSecond: 0, endSecond: 0.4),
            .init(text: " ", startSecond: 0.4, endSecond: 0.45),
            .init(text: "world.", startSecond: 0.45, endSecond: 0.9)
        ], language: "en", durationInSeconds: 0.9, providerMetadata: ["elevenlabs": [
            "sessionId": "session-1", "committedTranscriptsWithTimestamps": [["text": "Hello world.", "language_code": "en"]]
        ]]))
    ])
}

@Test func scribeValidatesBeforeConnecting() async throws {
    let (model, transport) = try scribe()
    for options: JSONValue in [
        ["commitStrategy": "turn_prediction"], ["filterBackgroundAudio": true, "includeTimestamps": true],
        ["filterBackgroundAudio": true, "includeLanguageDetection": true], ["transcriptEdit": ""]
    ] {
        await #expect(throws: AIError.self) {
            _ = try await model.stream(.init(audio: .chunks([]), inputAudioFormat: .init(mediaType: "audio/pcm"),
                                              providerOptions: ["elevenlabs": ["streaming": options]]))
        }
    }
    for format in [AIStreamingAudioFormat(mediaType: "audio/mp3"), .init(mediaType: "audio/pcmu", sampleRate: 16000), .init(mediaType: "audio/pcm", sampleRate: 12000)] {
        await #expect(throws: AIError.self) {
            _ = try await model.stream(.init(audio: .chunks([]), inputAudioFormat: format))
        }
    }
    #expect(transport.requests.isEmpty)
}

@Test func scribeLiveTurnPredictionAndLanguageOnly() async throws {
    let (model, transport) = try scribe("scribe_v3_live")
    let result = try await model.stream(.init(audio: .chunks([]), inputAudioFormat: .init(mediaType: "audio/pcmu"),
        providerOptions: ["elevenlabs": ["streaming": ["commitStrategy": "turn_prediction", "includeLanguageDetection": true]]]))
    let url = try #require(transport.requests.first?.url.absoluteString)
    #expect(url.contains("audio_format=ulaw_8000"))
    #expect(url.contains("include_timestamps=true"))
    #expect(url.contains("commit_strategy=turn_prediction"))
    try await startScribe(transport.socket)
    try transport.socket.receive(["message_type": "partial_transcript", "turn_probability": 0, "text": "Hola"])
    try transport.socket.receive(["message_type": "warning", "warning": "warning"])
    try transport.socket.receive(["message_type": "committed_transcript_with_timestamps", "text": "Hola", "language_code": "es", "words": [["text": "Hola", "start": 0, "end": 1]]])
    var parts: [StreamingTranscriptionPart] = []
    for try await part in result.stream { parts.append(part) }
    #expect(parts.contains(.transcriptPartial(id: "session-1:0", text: "Hola", providerMetadata: ["elevenlabs": ["turnProbability": 0]])))
    #expect(parts.last == .finish(.init(text: "Hola", language: "es", providerMetadata: ["elevenlabs": [
        "sessionId": "session-1", "warnings": ["warning"], "committedTranscriptsWithTimestamps": [["text": "Hola", "language_code": "es"]]
    ]])))
}

@Test func scribeTurnPredictionPreservesZeroAndOmitsNull() async throws {
    let (model, transport) = try scribe("scribe_v3_live")
    let result = try await model.stream(.init(audio: .chunks([Data([1])]), inputAudioFormat: .init(mediaType: "audio/pcm", sampleRate: 16000),
        providerOptions: ["elevenlabs": ["streaming": ["commitStrategy": "turn_prediction"]]]))
    let url = try #require(transport.requests.first?.url)
    let query = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
    #expect(Dictionary(grouping: query, by: \.name).mapValues { $0.compactMap(\.value) } == [
        "model_id": ["scribe_v3_live"], "audio_format": ["pcm_16000"], "commit_strategy": ["turn_prediction"]
    ])
    try await startScribe(transport.socket, expected: 2)
    try transport.socket.receive(["message_type": "partial_transcript", "text": "My", "turn_probability": 0])
    try transport.socket.receive(["message_type": "partial_transcript", "text": "My phone", "turn_probability": .null])
    try transport.socket.receive(["message_type": "partial_transcript", "text": "My phone.", "turn_probability": 0.08])
    try transport.socket.receive(["message_type": "committed_transcript", "text": "My phone."])
    var parts: [StreamingTranscriptionPart] = []
    for try await part in result.stream { parts.append(part) }
    #expect(parts == [
        .streamStart(warnings: []),
        .transcriptPartial(id: "session-1:0", text: "My", providerMetadata: ["elevenlabs": ["turnProbability": 0]]),
        .transcriptPartial(id: "session-1:0", text: "My phone"),
        .transcriptPartial(id: "session-1:0", text: "My phone.", providerMetadata: ["elevenlabs": ["turnProbability": 0.08]]),
        .transcriptFinal(id: "session-1:0", text: "My phone."),
        .finish(.init(text: "My phone.", providerMetadata: ["elevenlabs": ["sessionId": "session-1"]]))
    ])
}

@Test func scribeLiveQueryAndProviderFailuresKeepCallerOptionsPrivate() async throws {
    let (model, transport) = try scribe("scribe_v3_live")
    let result = try await model.stream(.init(audio: .chunks([]), inputAudioFormat: .init(mediaType: "audio/pcm"),
        providerOptions: ["elevenlabs": ["streaming": [
            "diarize": true, "entityDetection": ["email_address", "phone_number"], "entityRedaction": "pii",
            "entityRedactionMode": "entity_type", "multilangMode": true, "keyterms": ["Bluebird"],
            "transcriptEdit": "Write dates as YYYY-MM-DD"
        ]]]))
    let url = try #require(transport.requests.first?.url)
    let query = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
    let params = Dictionary(grouping: query, by: \.name).mapValues { $0.compactMap(\.value) }
    #expect(params["diarize"] == ["true"])
    #expect(params["entity_detection"] == ["email_address", "phone_number"])
    #expect(params["entity_redaction"] == ["pii"])
    #expect(params["entity_redaction_mode"] == ["entity_type"])
    #expect(params["multilang_mode"] == ["true"])
    #expect(params["keyterms"] == ["Bluebird"])
    #expect(params["transcript_edit"] == ["Write dates as YYYY-MM-DD"])
    try transport.socket.receive(["message_type": "rate_limited", "error": "Too many requests."])
    do {
        _ = try await result.finalTranscript()
        Issue.record("Expected rate limit")
    } catch let error as AIStreamingTranscriptionError {
        #expect(error.url == "wss://api.elevenlabs.io/v1/speech-to-text/realtime")
        #expect(!String(reflecting: error).contains("Bluebird"))
        #expect(!String(reflecting: error).contains("YYYY"))
        #expect(error.isRetryable)
    }
}

@Test(arguments: ["auth_error", "invalid_request", "quota_exceeded", "rate_limited", "queue_overflow",
                  "resource_exhausted", "transcriber_error", "error", "model_overloaded"])
func scribeLiveProviderErrorMetadata(_ type: String) async throws {
    let (model, transport) = try scribe("scribe_v3_live")
    let result = try await model.stream(.init(audio: .chunks([Data([1])]), inputAudioFormat: .init(mediaType: "audio/pcm")))
    let event: JSONValue = ["message_type": .string(type), "error": "Provider message."]
    transport.socket.open()
    try transport.socket.receive(event)
    do {
        _ = try await result.finalTranscript()
        Issue.record("Expected provider error")
    } catch let error as AIStreamingTranscriptionError {
        #expect(error.code == type)
        #expect(error.message == "Provider message.")
        #expect(error.rawValue == event)
        #expect(error.url == "wss://api.elevenlabs.io/v1/speech-to-text/realtime")
        #expect(error.isRetryable == ["rate_limited", "queue_overflow", "resource_exhausted", "transcriber_error", "error"].contains(type))
    }
    #expect(await weeklySpeechWait { transport.socket.closeCount == 1 })
}

@Test func scribeWaitsForEntitiesAndRedactionsAfterFinalCommit() async throws {
    let (model, transport) = try scribe("scribe_v3_live")
    let result = try await model.stream(.init(audio: .chunks([Data([1])]), inputAudioFormat: .init(mediaType: "audio/pcm"),
        providerOptions: ["elevenlabs": ["streaming": ["entityDetection": "all", "entityRedaction": "pii"]]]))
    let socket = transport.socket
    try await startScribe(socket, expected: 2)
    try socket.receive(["message_type": "committed_transcript", "text": "Call me at 555-0142."])
    try await Task.sleep(for: .milliseconds(400))
    #expect(socket.closeCount == 0)
    let entities: JSONValue = [["text": "555-0142", "entity_type": "phone_number", "start_char": 11, "end_char": 19]]
    try socket.receive(["message_type": "committed_transcript_entities", "text": "Call me at 555-0142.", "entities": entities])
    try socket.receive(["message_type": "redacted_transcript", "text": "Call me at 555-0142.", "redacted_text": "Call me at {PHONE_NUMBER_0}."])
    #expect(try await result.finalTranscript() == .init(text: "Call me at 555-0142.", providerMetadata: ["elevenlabs": [
        "sessionId": "session-1",
        "committedTranscriptEntities": [["text": "Call me at 555-0142.", "entities": entities]],
        "redactedTranscripts": [["text": "Call me at 555-0142.", "redacted_text": "Call me at {PHONE_NUMBER_0}."]]
    ]]))
}

@Test func scribeMergesSpeakersAndDropsCharacterTiming() async throws {
    let (model, transport) = try scribe("scribe_v3_live")
    let result = try await model.stream(.init(audio: .chunks([Data([1])]), inputAudioFormat: .init(mediaType: "audio/pcm"),
        providerOptions: ["elevenlabs": ["streaming": ["diarize": true]]]))
    let socket = transport.socket
    try await startScribe(socket, expected: 2)
    let drafts: JSONValue = [["text": "Hello", "start": 0, "end": 0.4, "type": "word", "speaker_id": .null]]
    try socket.receive(["message_type": "partial_transcript", "text": "Hello", "words": drafts])
    try socket.receive(["message_type": "committed_transcript", "text": "Hello there.", "segment_index": 0])
    try socket.receive(["message_type": "diarized_transcript", "text": "Hello there.", "segment_index": 0, "words": [
        ["text": "Hello", "start": 0, "end": 0.4, "type": "word", "speaker_id": .null, "characters": .null],
        ["text": "there.", "start": 0.5, "end": 0.9, "type": "word", "speaker_id": "speaker_1", "characters": ["t"]]
    ]])
    try socket.receive(["message_type": "committed_transcript", "text": "", "segment_index": 1])
    try socket.receive(["message_type": "diarized_transcript", "text": "", "segment_index": 1, "words": []])
    try socket.receive(["message_type": "speakers_merged", "from_speaker_id": "speaker_1", "to_speaker_id": "speaker_0"])
    var parts: [StreamingTranscriptionPart] = []
    for try await part in result.stream { parts.append(part) }
    #expect(parts == [
        .streamStart(warnings: []), .transcriptPartial(id: "session-1:0", text: "Hello", providerMetadata: ["elevenlabs": ["words": drafts]]),
        .transcriptFinal(id: "session-1:0", text: "Hello there.", providerMetadata: ["elevenlabs": ["segmentIndex": 0]]),
        .finish(.init(text: "Hello there.", providerMetadata: ["elevenlabs": [
            "sessionId": "session-1", "diarizedTranscripts": [["segment_index": 0, "text": "Hello there.", "words": [
                ["text": "Hello", "start": 0, "end": 0.4, "type": "word", "speaker_id": .null],
                ["text": "there.", "start": 0.5, "end": 0.9, "type": "word", "speaker_id": "speaker_0"]
            ]]]
        ]]))
    ])
}

@Test func scribePairsAnEmptyCommitAndTimestampOnlySegments() async throws {
    let (model, transport) = try scribe("scribe_v3_live")
    let result = try await model.stream(.init(audio: .chunks([Data([1])]), inputAudioFormat: .init(mediaType: "audio/pcm"),
        providerOptions: ["elevenlabs": ["streaming": ["includeTimestamps": true, "includeLanguageDetection": true,
                                                        "transcriptEdit": "Write numbers as digits."]]]))
    let socket = transport.socket
    try await startScribe(socket, expected: 2)
    try socket.receive(["message_type": "committed_transcript", "text": ""])
    try socket.receive(["message_type": "committed_transcript_with_timestamps", "text": "", "language_code": .null, "words": []])
    try socket.receive(["message_type": "committed_transcript_with_timestamps", "text": "Hello.", "language_code": "en",
                        "segment_index": 7, "words": [["text": "Hello.", "start": 0, "end": 0.4, "type": "word"]]])
    try socket.receive(["message_type": "committed_transcript", "text": "Goodbye."])
    try socket.receive(["message_type": "committed_transcript_with_timestamps", "text": "Goodbye.", "language_code": .null,
                        "words": [["text": "Goodbye.", "start": 1, "end": 1.4, "type": "word"]]])
    try socket.receive(["message_type": "edited_transcript", "text": "Goodbye.", "edited_text": "Goodbye."])
    var parts: [StreamingTranscriptionPart] = []
    for try await part in result.stream { parts.append(part) }
    #expect(parts == [
        .streamStart(warnings: []),
        .transcriptFinal(id: "session-1:0", text: "Hello.", startSecond: 0, endSecond: 0.4, providerMetadata: ["elevenlabs": ["segmentIndex": 7]]),
        .transcriptFinal(id: "session-1:1", text: "Goodbye."),
        .finish(.init(text: "Hello. Goodbye.", segments: [
            .init(text: "Hello.", startSecond: 0, endSecond: 0.4), .init(text: "Goodbye.", startSecond: 1, endSecond: 1.4)
        ], language: "en", durationInSeconds: 1.4, providerMetadata: ["elevenlabs": [
            "sessionId": "session-1", "committedTranscriptsWithTimestamps": [
                ["text": "Hello.", "language_code": "en"], ["text": "Goodbye.", "language_code": .null]
            ], "editedTranscripts": [["text": "Goodbye.", "edited_text": "Goodbye."]]
        ]]))
    ])
}

@Test(arguments: [false, true])
func scribeWaitsForBothRedactionsAcrossIdenticalOrOutOfOrderCommits(_ identical: Bool) async throws {
    let (model, transport) = try scribe("scribe_v3_live")
    let result = try await model.stream(.init(audio: .chunks([Data([1])]), inputAudioFormat: .init(mediaType: "audio/pcm"),
        providerOptions: ["elevenlabs": ["streaming": ["commitStrategy": "vad", "entityRedaction": "pii"]]]))
    let socket = transport.socket
    try await startScribe(socket, expected: 2)
    let first: JSONValue = "Call Jane."
    let second: JSONValue = identical ? first : "Bye."
    for text in [first, second] { try socket.receive(["message_type": "committed_transcript", "text": text]) }
    let last: JSONValue = ["message_type": "redacted_transcript", "text": second, "redacted_text": second]
    try socket.receive(last)
    try await Task.sleep(for: .milliseconds(300))
    #expect(socket.closeCount == 0)
    try socket.receive(["message_type": "redacted_transcript", "text": first, "redacted_text": "Call {NAME_0}."])
    let finish = try await result.finalTranscript()
    #expect(finish.providerMetadata["elevenlabs"]?["redactedTranscripts"] == [
        ["text": second, "redacted_text": second], ["text": first, "redacted_text": "Call {NAME_0}."]
    ])
}

@Test func scribeEmptyFinalCommitRejectionStillAllowsAnEdit() async throws {
    let (model, transport) = try scribe("scribe_v3_live")
    let pipe = AIStreamingAudioInput.makeStream()
    let result = try await model.stream(.init(audio: pipe.input, inputAudioFormat: .init(mediaType: "audio/pcm"),
        providerOptions: ["elevenlabs": ["streaming": ["commitStrategy": "vad", "transcriptEdit": "Write numbers as digits."]]]))
    _ = pipe.writer.send(Data([1]))
    let socket = transport.socket
    try await startScribe(socket)
    var iterator = result.stream.makeAsyncIterator()
    #expect(try await iterator.next() == .streamStart(warnings: []))
    try socket.receive(["message_type": "committed_transcript", "text": "Call me at one."])
    #expect(try await iterator.next() == .transcriptFinal(id: "session-1:0", text: "Call me at one."))
    pipe.writer.finish()
    #expect(await weeklySpeechWait { socket.sent.count == 2 })
    try socket.receive(["message_type": "insufficient_audio_activity", "error": "not enough audio"])
    try socket.receive(["message_type": "edited_transcript", "text": "Call me at one.", "edited_text": "Call me at 1."])
    #expect(try await iterator.next() == .finish(.init(text: "Call me at one.", providerMetadata: ["elevenlabs": [
        "sessionId": "session-1", "editedTranscripts": [["text": "Call me at one.", "edited_text": "Call me at 1."]]
    ]])))
}

@Test func scribeCancellationIgnoresLateDiarization() async throws {
    let (model, transport) = try scribe("scribe_v3_live")
    let result = try await model.stream(.init(audio: .chunks([Data([1])]), inputAudioFormat: .init(mediaType: "audio/pcm"),
        providerOptions: ["elevenlabs": ["streaming": ["diarize": true]]]))
    let socket = transport.socket
    try await startScribe(socket, expected: 2)
    var iterator = result.stream.makeAsyncIterator()
    _ = try await iterator.next()
    try socket.receive(["message_type": "committed_transcript", "text": "Hello", "segment_index": 0])
    #expect(try await iterator.next() == .transcriptFinal(id: "session-1:0", text: "Hello", providerMetadata: ["elevenlabs": ["segmentIndex": 0]]))
    result.cancel()
    #expect(await weeklySpeechWait { socket.closeCount == 1 })
    try socket.receive(["message_type": "diarized_transcript", "segment_index": 0, "text": "Hello", "words": []])
    #expect(try await iterator.next() == nil)
    #expect(socket.closeCount == 1)
}

@Test(arguments: [true, false])
func scribeFollowUpDeadlineHandlesMissingEditOrRedaction(_ redact: Bool) async throws {
    let (model, transport) = try scribe("scribe_v3_live")
    let options: JSONValue = redact ? ["entityRedaction": "pii", "entityDetection": "all"] : ["transcriptEdit": "Write numbers as digits."]
    let result = try await model.stream(.init(audio: .chunks([Data([1])]), inputAudioFormat: .init(mediaType: "audio/pcm"),
        providerOptions: ["elevenlabs": ["streaming": options]]))
    let socket = transport.socket
    try await startScribe(socket, expected: 2)
    let start = ContinuousClock.now
    try socket.receive(["message_type": "committed_transcript", "text": "Hello"])
    if redact {
        try await Task.sleep(for: .seconds(3))
        try socket.receive(["message_type": "committed_transcript_entities", "text": "Hello", "entities": []])
        do {
            _ = try await result.finalTranscript()
            Issue.record("Expected a missing redaction to fail the stream")
        } catch let error as AIStreamingTranscriptionError {
            #expect(error.message.contains("without a redacted transcript for every committed transcript"))
        }
    } else {
        let finish = try await result.finalTranscript()
        #expect(finish.text == "Hello")
        #expect(finish.providerMetadata["elevenlabs"]?["editedTranscripts"] == [])
    }
    let elapsed = ContinuousClock.now - start
    #expect(elapsed >= .seconds(5) && elapsed < .seconds(7))
}

@Test func scribeRetainsClosingReasonAndRejectsInvalidConfiguration() async throws {
    let (model, transport) = try scribe("scribe_v3_live")
    let pipe = AIStreamingAudioInput.makeStream()
    let result = try await model.stream(.init(audio: pipe.input, inputAudioFormat: .init(mediaType: "audio/pcm")))
    transport.socket.open()
    try transport.socket.receive(["message_type": "session_started", "session_id": "session-1"])
    transport.socket.continuation.yield(.closed(.init(code: 1011, reason: "internal error")))
    do {
        _ = try await result.finalTranscript()
        Issue.record("Expected early close")
    } catch let error as AIStreamingTranscriptionError {
        #expect(error.message == "ElevenLabs realtime transcription stream closed before completion (code 1011: internal error).")
        #expect(error.closeMetadata?.code == 1011)
        #expect(error.closeMetadata?.reason == "internal error")
    }
    let (other, second) = try scribe()
    let invalid = try await other.stream(.init(audio: .chunks([Data([1])]), inputAudioFormat: .init(mediaType: "audio/pcm"),
        providerOptions: ["elevenlabs": ["languageCode": "xx"]]))
    try second.socket.receive(["message_type": "invalid_request", "error": "language_code 'xx' is not supported"])
    do {
        _ = try await invalid.finalTranscript()
        Issue.record("Expected invalid request")
    } catch let error as AIStreamingTranscriptionError {
        #expect(error.message == "language_code 'xx' is not supported")
        #expect(!error.isRetryable)
    }
}

@Test func scribeRejectsMissingRedactionsOnClose() async throws {
    let (model, transport) = try scribe("scribe_v3_live")
    let result = try await model.stream(.init(audio: .chunks([]), inputAudioFormat: .init(mediaType: "audio/pcm"),
        providerOptions: ["elevenlabs": ["streaming": ["entityRedaction": ["email"]]]]))
    try await startScribe(transport.socket)
    for _ in 0..<2 { try transport.socket.receive(["message_type": "committed_transcript", "text": "same"]) }
    try transport.socket.receive(["message_type": "redacted_transcript", "text": "same", "redacted_text": "[redacted]"])
    transport.socket.closed()
    await #expect(throws: AIStreamingTranscriptionError.self) { _ = try await result.finalTranscript() }
}

@Test func scribeFailsOnUnknownProviderErrorAndCancelsInput() async throws {
    let (model, transport) = try scribe()
    let pipe = AIStreamingAudioInput.makeStream()
    let result = try await model.stream(.init(audio: pipe.input, inputAudioFormat: .init(mediaType: "audio/pcm")))
    try transport.socket.receive(["message_type": "new_error", "error": "Failed"])
    do {
        _ = try await result.finalTranscript()
        Issue.record("Expected provider error")
    } catch let error as AIStreamingTranscriptionError {
        #expect(error.code == "new_error")
        #expect(error.message == "Failed")
    }
    #expect(pipe.writer.send(Data()) == .terminated)
}

@Test func scribeDeadlineDoesNotMoveForLateEvents() {
    for (elapsed, pending, diarized, remaining) in [
        (0, true, false, 5000), (3000, true, false, 2000), (400, false, false, 250),
        (400, false, true, 4600), (4900, false, false, 100), (5000, true, true, 0), (5100, false, false, 0)
    ] {
        let delay = scribeFinishDelay(now: UInt64(elapsed) * 1_000_000, deadline: 5_000_000_000, pending: pending, diarized: diarized)
        #expect(delay == UInt64(remaining) * 1_000_000)
    }
}

@Test func scribeKeepsLanguageForEveryCommit() async throws {
    let (model, transport) = try scribe("scribe_v3_live")
    let result = try await model.stream(.init(audio: .chunks([Data([1])]), inputAudioFormat: .init(mediaType: "audio/pcm"),
        providerOptions: ["elevenlabs": ["streaming": ["includeLanguageDetection": true, "multilangMode": true]]]))
    let socket = transport.socket
    try await startScribe(socket, expected: 2)
    for (text, language, word) in [("Thanks, John.", "en", "Thanks,"), ("Nos vemos.", "es", "Nos")] {
        try socket.receive(["message_type": "committed_transcript", "text": .string(text)])
        try socket.receive(["message_type": "committed_transcript_with_timestamps", "text": .string(text),
            "language_code": .string(language), "words": [["text": .string(word), "start": 0, "end": 0.4, "type": "word"]]])
    }
    try socket.receive(["message_type": "committed_transcript_with_timestamps", "text": "", "language_code": .null])
    try socket.receive(["message_type": "committed_transcript", "text": ""])
    let final = try await result.finalTranscript()
    #expect(final.text == "Thanks, John. Nos vemos.")
    #expect(final.language == "es")
    #expect(final.segments.isEmpty)
    #expect(final.providerMetadata["elevenlabs"]?["committedTranscriptsWithTimestamps"] == [
        ["text": "Thanks, John.", "language_code": "en"], ["text": "Nos vemos.", "language_code": "es"]
    ])
}

@Test(arguments: [true, false])
func scribeFinalEditOnlyNeedsTheLastNonemptyCommit(_ timestampOnly: Bool) async throws {
    let (model, transport) = try scribe("scribe_v3_live")
    let result = try await model.stream(.init(audio: .chunks([Data([1])]), inputAudioFormat: .init(mediaType: "audio/pcm"),
        providerOptions: ["elevenlabs": ["languageCode": "en", "streaming": [
            "includeTimestamps": .bool(timestampOnly), "transcriptEdit": "Write numbers as digits."
        ]]]))
    let socket = transport.socket
    try await startScribe(socket, expected: 2)
    if timestampOnly {
        try socket.receive(["message_type": "committed_transcript_with_timestamps", "text": "I have two cats.",
                            "language_code": .null, "words": [["text": "I", "start": 0, "end": 0.1, "type": "word"]]])
    } else {
        try socket.receive(["message_type": "committed_transcript", "text": "Hi there."])
        try socket.receive(["message_type": "committed_transcript", "text": "I have two cats."])
    }
    try await Task.sleep(for: .milliseconds(400))
    #expect(socket.closeCount == 0)
    try socket.receive(["message_type": "edited_transcript", "text": "", "edited_text": "ignored"])
    try socket.receive(["message_type": "edited_transcript", "text": "I have two cats.", "edited_text": "I have 2 cats."])
    let finish = try await result.finalTranscript()
    #expect(finish.text == (timestampOnly ? "I have two cats." : "Hi there. I have two cats."))
    #expect(finish.language == "en")
    #expect(finish.providerMetadata["elevenlabs"]?["editedTranscripts"] == [["text": "I have two cats.", "edited_text": "I have 2 cats."]])
}

@Test(arguments: [true, false])
func scribePropagatesRedactionFailureOrUntitledError(_ redact: Bool) async throws {
    let (model, transport) = try scribe("scribe_v3_live")
    let result = try await model.stream(.init(audio: .chunks([Data([1])]), inputAudioFormat: .init(mediaType: "audio/pcm"),
        providerOptions: ["elevenlabs": ["streaming": ["entityRedaction": "pii"]]]))
    let socket = transport.socket
    try await startScribe(socket, expected: 2)
    if redact {
        try socket.receive(["message_type": "committed_transcript", "text": "Hello"])
        try socket.receive(["message_type": "error", "error": "Entity detection failed"])
    } else {
        try socket.receive(["message_type": "transcriber_error"])
    }
    do {
        _ = try await result.finalTranscript()
        Issue.record("Expected provider failure")
    } catch let error as AIStreamingTranscriptionError {
        #expect(error.message == (redact ? "Entity detection failed" : "ElevenLabs realtime transcription error"))
        #expect(error.isRetryable)
    }
    #expect(await weeklySpeechWait { socket.closeCount == 1 })
}
