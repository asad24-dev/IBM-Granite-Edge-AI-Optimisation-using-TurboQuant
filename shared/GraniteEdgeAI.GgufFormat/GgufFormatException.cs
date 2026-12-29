namespace GraniteEdgeAI.GgufFormat;

/// <summary>
/// Stops reading at the first problem. It never leaves <see cref="GgufHeaderReader"/>.
/// </summary>
#pragma warning disable CA1064 // Internal by design: callers receive a GgufHeaderProblem.
internal sealed class GgufFormatException(GgufHeaderProblem problem) : Exception
{
    internal GgufHeaderProblem Problem { get; } = problem;
}
#pragma warning restore CA1064
