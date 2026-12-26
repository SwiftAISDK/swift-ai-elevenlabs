import SwiftAIProvider

/// Endpoint metadata from the published npm model catalog. No credentials are required.
public func elevenLabsModelCapabilities(_ modelID: String) -> AIModelCapabilityDescription? {
    publishedModelCatalog.description(for: modelID)
}

// Source: @ai-sdk/elevenlabs@3.0.104 published model capability lookup.
private let publishedModelCatalog = try! AIModelCapabilityCatalog(
    provider: "elevenlabs",
    groupsJSON: #"""
    [
      {
        "endpoints": {
          "speech": {
            "capabilities": {
              "instructions": false,
              "speech": true,
              "streaming": {
                "condition": "Requires providerOptions.elevenlabs.dialogue."
              }
            },
            "operation": "speech",
            "providerOptions": {
              "applyLanguageTextNormalization": {
                "description": "Apply language text normalization.",
                "support": true
              },
              "applyTextNormalization": {
                "description": "Apply text normalization.",
                "support": true
              },
              "compositionPlan": {
                "description": "Native music composition plan; replaces the text prompt.",
                "support": false
              },
              "dialogue": {
                "description": "Voice settings for streaming text-to-dialogue.",
                "support": {
                  "condition": "Streaming dialogue only; eleven_v3_conversational accepts one voice."
                }
              },
              "durationSeconds": {
                "description": "Duration seconds.",
                "support": false
              },
              "enableLogging": {
                "description": "Enable logging.",
                "support": true
              },
              "forceInstrumental": {
                "description": "Force instrumental.",
                "support": false
              },
              "inputs": {
                "description": "Text and voice pairs for non-streaming text-to-dialogue.",
                "support": {
                  "condition": "Non-streaming text-to-dialogue only."
                }
              },
              "languageCode": {
                "description": "Language code.",
                "support": true
              },
              "loop": {
                "description": "Loop.",
                "support": false
              },
              "musicLengthMs": {
                "description": "Music length ms.",
                "support": false
              },
              "nextRequestIds": {
                "description": "Next request ids.",
                "support": true
              },
              "nextText": {
                "description": "Next text.",
                "support": true
              },
              "previousRequestIds": {
                "description": "Previous request ids.",
                "support": true
              },
              "previousText": {
                "description": "Previous text.",
                "support": true
              },
              "promptInfluence": {
                "description": "Prompt influence.",
                "support": false
              },
              "pronunciationDictionaryLocators": {
                "description": "Pronunciation dictionary locators.",
                "support": true
              },
              "seed": {
                "description": "Seed.",
                "support": true
              },
              "streaming": {
                "description": "WebSocket speech settings; not used by non-streaming generation.",
                "support": {
                  "condition": "Streaming speech only."
                }
              },
              "voiceSettings": {
                "description": "Voice settings.",
                "support": true
              },
              "withTimestamps": {
                "description": "Return character alignment for speech or lyric word timestamps for music.",
                "support": true
              }
            }
          }
        },
        "modelIDs": [
          "eleven_v4",
          "eleven_v4_turbo",
          "eleven_v3",
          "eleven_v3_conversational"
        ]
      },
      {
        "endpoints": {
          "speech": {
            "capabilities": {
              "instructions": false,
              "speech": true,
              "streaming": true
            },
            "operation": "speech",
            "providerOptions": {
              "applyLanguageTextNormalization": {
                "description": "Apply language text normalization.",
                "support": true
              },
              "applyTextNormalization": {
                "description": "Apply text normalization.",
                "support": true
              },
              "compositionPlan": {
                "description": "Native music composition plan; replaces the text prompt.",
                "support": false
              },
              "dialogue": {
                "description": "Voice settings for streaming text-to-dialogue.",
                "support": false
              },
              "durationSeconds": {
                "description": "Duration seconds.",
                "support": false
              },
              "enableLogging": {
                "description": "Enable logging.",
                "support": true
              },
              "forceInstrumental": {
                "description": "Force instrumental.",
                "support": false
              },
              "inputs": {
                "description": "Text and voice pairs for non-streaming text-to-dialogue.",
                "support": {
                  "condition": "Non-streaming text-to-dialogue only."
                }
              },
              "languageCode": {
                "description": "Language code.",
                "support": true
              },
              "loop": {
                "description": "Loop.",
                "support": false
              },
              "musicLengthMs": {
                "description": "Music length ms.",
                "support": false
              },
              "nextRequestIds": {
                "description": "Next request ids.",
                "support": true
              },
              "nextText": {
                "description": "Next text.",
                "support": true
              },
              "previousRequestIds": {
                "description": "Previous request ids.",
                "support": true
              },
              "previousText": {
                "description": "Previous text.",
                "support": true
              },
              "promptInfluence": {
                "description": "Prompt influence.",
                "support": false
              },
              "pronunciationDictionaryLocators": {
                "description": "Pronunciation dictionary locators.",
                "support": true
              },
              "seed": {
                "description": "Seed.",
                "support": true
              },
              "streaming": {
                "description": "WebSocket speech settings; not used by non-streaming generation.",
                "support": {
                  "condition": "Streaming speech only."
                }
              },
              "voiceSettings": {
                "description": "Voice settings.",
                "support": true
              },
              "withTimestamps": {
                "description": "Return character alignment for speech or lyric word timestamps for music.",
                "support": true
              }
            }
          }
        },
        "modelIDs": [
          "eleven_multilingual_v2",
          "eleven_flash_v2_5",
          "eleven_flash_v2",
          "eleven_turbo_v2_5",
          "eleven_turbo_v2"
        ]
      },
      {
        "endpoints": {
          "speech": {
            "capabilities": {
              "instructions": false,
              "speech": true,
              "streaming": false
            },
            "operation": "speech",
            "providerOptions": {
              "applyLanguageTextNormalization": {
                "description": "Apply language text normalization.",
                "support": true
              },
              "applyTextNormalization": {
                "description": "Apply text normalization.",
                "support": true
              },
              "compositionPlan": {
                "description": "Native music composition plan; replaces the text prompt.",
                "support": false
              },
              "dialogue": {
                "description": "Voice settings for streaming text-to-dialogue.",
                "support": false
              },
              "durationSeconds": {
                "description": "Duration seconds.",
                "support": false
              },
              "enableLogging": {
                "description": "Enable logging.",
                "support": true
              },
              "forceInstrumental": {
                "description": "Force instrumental.",
                "support": false
              },
              "inputs": {
                "description": "Text and voice pairs for non-streaming text-to-dialogue.",
                "support": {
                  "condition": "Non-streaming text-to-dialogue only."
                }
              },
              "languageCode": {
                "description": "Language code.",
                "support": true
              },
              "loop": {
                "description": "Loop.",
                "support": false
              },
              "musicLengthMs": {
                "description": "Music length ms.",
                "support": false
              },
              "nextRequestIds": {
                "description": "Next request ids.",
                "support": true
              },
              "nextText": {
                "description": "Next text.",
                "support": true
              },
              "previousRequestIds": {
                "description": "Previous request ids.",
                "support": true
              },
              "previousText": {
                "description": "Previous text.",
                "support": true
              },
              "promptInfluence": {
                "description": "Prompt influence.",
                "support": false
              },
              "pronunciationDictionaryLocators": {
                "description": "Pronunciation dictionary locators.",
                "support": true
              },
              "seed": {
                "description": "Seed.",
                "support": true
              },
              "streaming": {
                "description": "WebSocket speech settings; not used by non-streaming generation.",
                "support": {
                  "condition": "Streaming speech only."
                }
              },
              "voiceSettings": {
                "description": "Voice settings.",
                "support": true
              },
              "withTimestamps": {
                "description": "Return character alignment for speech or lyric word timestamps for music.",
                "support": true
              }
            }
          }
        },
        "modelIDs": [
          "eleven_monolingual_v1",
          "eleven_multilingual_v1"
        ]
      },
      {
        "endpoints": {
          "speech": {
            "capabilities": {
              "instructions": false,
              "speech": true,
              "streaming": false
            },
            "operation": "speech",
            "providerOptions": {
              "applyLanguageTextNormalization": {
                "description": "Apply language text normalization.",
                "support": false
              },
              "applyTextNormalization": {
                "description": "Apply text normalization.",
                "support": false
              },
              "compositionPlan": {
                "description": "Native music composition plan; replaces the text prompt.",
                "support": {
                  "condition": "Music only; cannot be combined with musicLengthMs or forceInstrumental."
                }
              },
              "dialogue": {
                "description": "Voice settings for streaming text-to-dialogue.",
                "support": false
              },
              "durationSeconds": {
                "description": "Duration seconds.",
                "support": false
              },
              "enableLogging": {
                "description": "Enable logging.",
                "support": true
              },
              "forceInstrumental": {
                "description": "Force instrumental.",
                "support": true
              },
              "inputs": {
                "description": "Text and voice pairs for non-streaming text-to-dialogue.",
                "support": false
              },
              "languageCode": {
                "description": "Language code.",
                "support": false
              },
              "loop": {
                "description": "Loop.",
                "support": false
              },
              "musicLengthMs": {
                "description": "Music length ms.",
                "support": true
              },
              "nextRequestIds": {
                "description": "Next request ids.",
                "support": false
              },
              "nextText": {
                "description": "Next text.",
                "support": false
              },
              "previousRequestIds": {
                "description": "Previous request ids.",
                "support": false
              },
              "previousText": {
                "description": "Previous text.",
                "support": false
              },
              "promptInfluence": {
                "description": "Prompt influence.",
                "support": false
              },
              "pronunciationDictionaryLocators": {
                "description": "Pronunciation dictionary locators.",
                "support": false
              },
              "seed": {
                "description": "Seed.",
                "support": true
              },
              "streaming": {
                "description": "WebSocket speech settings; not used by non-streaming generation.",
                "support": false
              },
              "voiceSettings": {
                "description": "Voice settings.",
                "support": false
              },
              "withTimestamps": {
                "description": "Return character alignment for speech or lyric word timestamps for music.",
                "support": true
              }
            }
          }
        },
        "modelIDs": [
          "music_v2_5",
          "music_v2",
          "music_v1"
        ]
      },
      {
        "endpoints": {
          "speech": {
            "capabilities": {
              "instructions": false,
              "speech": true,
              "streaming": false
            },
            "operation": "speech",
            "providerOptions": {
              "applyLanguageTextNormalization": {
                "description": "Apply language text normalization.",
                "support": false
              },
              "applyTextNormalization": {
                "description": "Apply text normalization.",
                "support": false
              },
              "compositionPlan": {
                "description": "Native music composition plan; replaces the text prompt.",
                "support": false
              },
              "dialogue": {
                "description": "Voice settings for streaming text-to-dialogue.",
                "support": false
              },
              "durationSeconds": {
                "description": "Duration seconds.",
                "support": true
              },
              "enableLogging": {
                "description": "Enable logging.",
                "support": true
              },
              "forceInstrumental": {
                "description": "Force instrumental.",
                "support": false
              },
              "inputs": {
                "description": "Text and voice pairs for non-streaming text-to-dialogue.",
                "support": false
              },
              "languageCode": {
                "description": "Language code.",
                "support": false
              },
              "loop": {
                "description": "Loop.",
                "support": true
              },
              "musicLengthMs": {
                "description": "Music length ms.",
                "support": false
              },
              "nextRequestIds": {
                "description": "Next request ids.",
                "support": false
              },
              "nextText": {
                "description": "Next text.",
                "support": false
              },
              "previousRequestIds": {
                "description": "Previous request ids.",
                "support": false
              },
              "previousText": {
                "description": "Previous text.",
                "support": false
              },
              "promptInfluence": {
                "description": "Prompt influence.",
                "support": true
              },
              "pronunciationDictionaryLocators": {
                "description": "Pronunciation dictionary locators.",
                "support": false
              },
              "seed": {
                "description": "Seed.",
                "support": false
              },
              "streaming": {
                "description": "WebSocket speech settings; not used by non-streaming generation.",
                "support": false
              },
              "voiceSettings": {
                "description": "Voice settings.",
                "support": false
              },
              "withTimestamps": {
                "description": "Return character alignment for speech or lyric word timestamps for music.",
                "support": false
              }
            }
          }
        },
        "modelIDs": [
          "eleven_text_to_sound_v2",
          "eleven_text_to_sound_v3"
        ]
      },
      {
        "endpoints": {
          "transcription": {
            "capabilities": {
              "duration": true,
              "language": true,
              "languageDetection": false,
              "segments": true,
              "streaming": false,
              "timestamps": false,
              "transcription": true,
              "turnPrediction": false
            },
            "operation": "transcription",
            "providerOptions": {
              "diarize": {
                "description": "Identify speakers in batch transcripts.",
                "support": true
              },
              "fileFormat": {
                "description": "Input audio format for batch transcription.",
                "support": true
              },
              "languageCode": {
                "description": "Language hint for transcription.",
                "support": true
              },
              "numSpeakers": {
                "description": "Expected speaker count for batch transcription.",
                "support": true
              },
              "numbersFormat": {
                "description": "Write numbers as digits or words in batch transcripts.",
                "support": false
              },
              "secondaryLanguageCodes": {
                "description": "Other languages that may be spoken in batch audio.",
                "support": false
              },
              "sourceUrl": {
                "description": "Transcribe a remote audio source in batch mode.",
                "support": true
              },
              "streaming": {
                "description": "Scribe realtime transcription settings.",
                "support": false
              },
              "tagAudioEvents": {
                "description": "Include audio event tags in batch transcripts.",
                "support": true
              },
              "timestampsGranularity": {
                "description": "Timestamp precision for batch transcription.",
                "support": true
              }
            }
          }
        },
        "modelIDs": [
          "scribe_v1",
          "scribe_v1_experimental",
          "scribe_v2"
        ]
      },
      {
        "endpoints": {
          "transcription": {
            "capabilities": {
              "duration": true,
              "language": true,
              "languageDetection": true,
              "segments": true,
              "streaming": true,
              "timestamps": true,
              "transcription": false,
              "turnPrediction": false
            },
            "operation": "transcription",
            "providerOptions": {
              "diarize": {
                "description": "Identify speakers in batch transcripts.",
                "support": false
              },
              "fileFormat": {
                "description": "Input audio format for batch transcription.",
                "support": false
              },
              "languageCode": {
                "description": "Language hint for transcription.",
                "support": true
              },
              "numSpeakers": {
                "description": "Expected speaker count for batch transcription.",
                "support": false
              },
              "numbersFormat": {
                "description": "Write numbers as digits or words in batch transcripts.",
                "support": false
              },
              "secondaryLanguageCodes": {
                "description": "Other languages that may be spoken in batch audio.",
                "support": false
              },
              "sourceUrl": {
                "description": "Transcribe a remote audio source in batch mode.",
                "support": false
              },
              "streaming": {
                "description": "Scribe realtime transcription settings.",
                "support": true
              },
              "tagAudioEvents": {
                "description": "Include audio event tags in batch transcripts.",
                "support": false
              },
              "timestampsGranularity": {
                "description": "Timestamp precision for batch transcription.",
                "support": false
              }
            }
          }
        },
        "modelIDs": [
          "scribe_v2_realtime"
        ]
      },
      {
        "endpoints": {
          "transcription": {
            "capabilities": {
              "duration": true,
              "language": true,
              "languageDetection": false,
              "segments": true,
              "streaming": false,
              "timestamps": false,
              "transcription": true,
              "turnPrediction": false
            },
            "operation": "transcription",
            "providerOptions": {
              "diarize": {
                "description": "Identify speakers in batch transcripts.",
                "support": true
              },
              "fileFormat": {
                "description": "Input audio format for batch transcription.",
                "support": true
              },
              "languageCode": {
                "description": "Language hint for transcription.",
                "support": true
              },
              "numSpeakers": {
                "description": "Expected speaker count for batch transcription.",
                "support": true
              },
              "numbersFormat": {
                "description": "Write numbers as digits or words in batch transcripts.",
                "support": true
              },
              "secondaryLanguageCodes": {
                "description": "Other languages that may be spoken in batch audio.",
                "support": true
              },
              "sourceUrl": {
                "description": "Transcribe a remote audio source in batch mode.",
                "support": true
              },
              "streaming": {
                "description": "Scribe realtime transcription settings.",
                "support": false
              },
              "tagAudioEvents": {
                "description": "Include audio event tags in batch transcripts.",
                "support": true
              },
              "timestampsGranularity": {
                "description": "Timestamp precision for batch transcription.",
                "support": true
              }
            }
          }
        },
        "modelIDs": [
          "scribe_v3"
        ]
      },
      {
        "endpoints": {
          "transcription": {
            "capabilities": {
              "duration": true,
              "language": true,
              "languageDetection": true,
              "segments": true,
              "streaming": true,
              "timestamps": true,
              "transcription": false,
              "turnPrediction": true
            },
            "operation": "transcription",
            "providerOptions": {
              "diarize": {
                "description": "Identify speakers in batch transcripts.",
                "support": false
              },
              "fileFormat": {
                "description": "Input audio format for batch transcription.",
                "support": false
              },
              "languageCode": {
                "description": "Language hint for transcription.",
                "support": true
              },
              "numSpeakers": {
                "description": "Expected speaker count for batch transcription.",
                "support": false
              },
              "numbersFormat": {
                "description": "Write numbers as digits or words in batch transcripts.",
                "support": false
              },
              "secondaryLanguageCodes": {
                "description": "Other languages that may be spoken in batch audio.",
                "support": false
              },
              "sourceUrl": {
                "description": "Transcribe a remote audio source in batch mode.",
                "support": false
              },
              "streaming": {
                "description": "Scribe realtime transcription settings.",
                "support": true
              },
              "tagAudioEvents": {
                "description": "Include audio event tags in batch transcripts.",
                "support": false
              },
              "timestampsGranularity": {
                "description": "Timestamp precision for batch transcription.",
                "support": false
              }
            }
          }
        },
        "modelIDs": [
          "scribe_v3_live"
        ]
      }
    ]
    """#
)
