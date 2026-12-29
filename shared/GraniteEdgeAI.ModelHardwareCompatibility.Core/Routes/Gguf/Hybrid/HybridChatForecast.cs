using GraniteEdgeAI.ModelHardwareCompatibility.Core.Domain;

namespace GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;

/// <summary>
/// Memory that a chat adds to the engine after loading. It is private memory, so it
/// comes on top of all three totals of <see cref="HybridMemoryEstimate"/>.
///
/// It counts checkpoints and the working space for attention scores only. Measured
/// growth was 1.2 to 4.2 MiB higher, so both numbers need a margin.
/// </summary>
internal sealed record HybridChatForecast
{
    /// <summary>The engine before the first message.</summary>
    internal required HybridMemoryEstimate Loaded { get; init; }

    /// <summary>One step for each request.</summary>
    internal required IReadOnlyList<HybridChatStep> Steps { get; init; }

    /// <summary>The most memory that these requests add. Zero without requests.</summary>
    internal required ByteCount Growth { get; init; }

    /// <summary>
    /// The most that these two parts can add in any chat with this context and checkpoint
    /// limit. Use it when the messages are not known.
    /// </summary>
    internal required ByteCount LargestPossibleGrowth { get; init; }
}
