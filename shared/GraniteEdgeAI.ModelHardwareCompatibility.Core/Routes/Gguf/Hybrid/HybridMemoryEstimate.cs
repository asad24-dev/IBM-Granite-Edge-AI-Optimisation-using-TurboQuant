using GraniteEdgeAI.ModelHardwareCompatibility.Core.Domain;

namespace GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;

/// <summary>
/// Memory of the engine process right after loading, before the first message. It
/// leaves out the growth during a chat, the app itself and any safety margin.
/// </summary>
internal sealed record HybridMemoryEstimate
{
    /// <summary>All weights, mapped from the model file.</summary>
    internal required ByteCount Weights { get; init; }

    /// <summary>Second copy of some weights in a faster layout.</summary>
    internal required ByteCount SecondCopy { get; init; }

    internal required ByteCount AttentionCache { get; init; }

    internal required ByteCount RecurrentState { get; init; }

    /// <summary>Working space for one step.</summary>
    internal required ByteCount ComputeBuffer { get; init; }

    internal required ByteCount OutputBuffer { get; init; }

    /// <summary>The engine's own list of calculation steps.</summary>
    internal required ByteCount Bookkeeping { get; init; }

    /// <summary>Everything else that the engine reserves. Fitted, not calculated.</summary>
    internal required ByteCount OtherPrivate { get; init; }

    /// <summary>Everything else that is in RAM after loading. Fitted, not calculated.</summary>
    internal required ByteCount OtherInRam { get; init; }

    /// <summary>
    /// Memory that belongs to the engine only. Windows cannot drop it, only
    /// compress it or write it to disk.
    /// </summary>
    internal ByteCount PrivateMemory =>
        SecondCopy.Add(AttentionCache).Add(RecurrentState).Add(ComputeBuffer)
            .Add(OutputBuffer).Add(Bookkeeping).Add(OtherPrivate);

    /// <summary>
    /// RAM in use on a quiet computer, before the first message. Some private memory,
    /// such as the compute buffer, is reserved but not used yet, so this is not
    /// private memory plus weights.
    /// </summary>
    internal ByteCount RamAfterLoading =>
        Weights.Add(SecondCopy).Add(AttentionCache).Add(RecurrentState).Add(OtherInRam);

    /// <summary>
    /// Weights that the engine reads from the file for every token. The originals of
    /// copied weights are left out, because the engine should not need them again. That
    /// is still to be confirmed on the 8 GB laptop.
    /// </summary>
    internal ByteCount WeightsStillRead => Weights.Subtract(SecondCopy);

    /// <summary>
    /// Memory that the engine needs to keep in RAM to answer without reading weights
    /// from the disk again. A chat adds to this.
    /// </summary>
    internal ByteCount NeededMemory => PrivateMemory.Add(WeightsStillRead);
}
