namespace GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;

/// <summary>
/// One request that the engine accepted, in the engine's own tokens. Do not fill in 0
/// for a value that you do not know, because the forecast is then too low. Use
/// <see cref="HybridChatForecast.LargestPossibleGrowth"/> instead.
/// </summary>
/// <param name="Input">Length of the whole input, with the chat so far.</param>
/// <param name="BeforeLastMessage">
/// Length of the input before the last user message. 0 only when the engine does not
/// know it, for example for text without a chat template.
/// </param>
/// <param name="Shared">
/// How much of the start of the input is the same as what the engine holds from the
/// request before, answer included. 0 for the first request, or when the request asks
/// the engine not to reuse anything.
/// </param>
/// <param name="Answer">
/// Length of the answer, with its end token. For a cancelled answer, the tokens made so
/// far, or 1 when it was cancelled before the answer began.
/// </param>
internal readonly record struct HybridChatRequest(int Input, int BeforeLastMessage, int Shared, int Answer)
{
    /// <summary>
    /// Tokens that the engine holds after the answer. It does not read the last token
    /// of the answer.
    /// </summary>
    internal long Held => (long)Input + Answer - 1;

    /// <summary>Whether this request can follow one that left the given tokens in the engine.</summary>
    /// <remarks>The engine always leaves one place in the context free.</remarks>
    internal bool IsPossible(int context, long heldBefore) =>
        Input > 1
        && Answer > 0
        && Held < context
        && BeforeLastMessage >= 0
        && BeforeLastMessage < Input
        && Shared >= 0
        && Shared <= Math.Min(Input, heldBefore);
}
