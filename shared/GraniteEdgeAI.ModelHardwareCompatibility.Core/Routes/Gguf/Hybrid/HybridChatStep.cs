namespace GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;

/// <summary>
/// What the engine does with its checkpoints during one request. A checkpoint is a
/// saved copy of the recurrent state, named here by the number of tokens before it.
/// </summary>
/// <param name="Restored">The checkpoint that the engine went back to, if any.</param>
/// <param name="Erased">Checkpoints that no longer match the chat.</param>
/// <param name="Dropped">Oldest checkpoints, removed to stay within the limit.</param>
/// <param name="Saved">New checkpoints.</param>
/// <param name="Read">Input tokens that the engine had to read.</param>
internal sealed record HybridChatStep(
    int? Restored,
    IReadOnlyList<int> Erased,
    IReadOnlyList<int> Dropped,
    IReadOnlyList<int> Saved,
    int Read);
