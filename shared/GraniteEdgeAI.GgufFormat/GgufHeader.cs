namespace GraniteEdgeAI.GgufFormat;

/// <summary>Everything read from the start of one GGUF file.</summary>
public sealed class GgufHeader
{
    internal GgufHeader(
        uint version,
        GgufMetadata metadata,
        IReadOnlyList<GgufTensor> tensors,
        ulong weightBytes,
        ulong requiredFileLength)
    {
        Version = version;
        Metadata = metadata;
        Tensors = tensors;
        WeightBytes = weightBytes;
        RequiredFileLength = requiredFileLength;
    }

    public uint Version { get; }

    public GgufMetadata Metadata { get; }

    /// <summary>All weight blocks, in file order.</summary>
    public IReadOnlyList<GgufTensor> Tensors { get; }

    /// <summary>Total size of the weights, without padding.</summary>
    public ulong WeightBytes { get; }

    /// <summary>
    /// Length a complete file must have at least. A shorter file is damaged or
    /// only partly downloaded, even when its header is readable.
    /// </summary>
    public ulong RequiredFileLength { get; }
}
