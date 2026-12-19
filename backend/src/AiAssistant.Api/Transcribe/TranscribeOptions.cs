namespace AiAssistant.Api.Transcribe;

/// <summary>Settings for voice transcription. Bound from the "Transcribe" config section.</summary>
public sealed class TranscribeOptions
{
    /// <summary>Largest recording, in decoded bytes. 2.5 MB is about 75 s of 16 kHz mono WAV.</summary>
    public int MaxAudioBytes { get; set; } = 2_500_000;

    /// <summary>
    /// The system prompt for transcription: write what was said, in the language(s) it was said in,
    /// tidy it up, and never translate, answer or add anything.
    /// </summary>
    public string Prompt { get; set; } =
        "You transcribe voice messages for a chat app. Write exactly what the speaker said, in the language(s) "
        + "they spoke; keep mixed Arabic and English as spoken, and Egyptian Arabic as Egyptian Arabic. "
        + "Write English words (technical terms, product names) in Latin letters, the way an Arabic speaker "
        + "types them, e.g. \"عايز أعمل deploy للـ backend\". Use only standard Arabic letters for Arabic "
        + "(never Persian or Urdu letters such as پ or ڈ). "
        + "Fix punctuation and words that were clearly misheard. Do not translate, do not answer or comment, "
        + "do not add anything. Reply with the text only. Never guess: if the audio has no clear human speech "
        + "(silence, noise, music, beeps), reply with exactly " + NoSpeech + " and nothing else.";

    /// <summary>What the model answers when it heard no speech. The endpoint turns it into empty text.</summary>
    public const string NoSpeech = "[no speech]";
}
