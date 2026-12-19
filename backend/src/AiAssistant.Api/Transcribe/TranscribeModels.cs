using AiAssistant.Api.Chat;

namespace AiAssistant.Api.Transcribe;

/// <summary>Body of <c>POST /api/transcribe</c>: one recording, inline as base64.</summary>
public sealed record TranscribeRequest(MediaDto? Audio);
