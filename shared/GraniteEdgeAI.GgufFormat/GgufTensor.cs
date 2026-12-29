namespace GraniteEdgeAI.GgufFormat;

/// <summary>One block of weights as described by the header. No weights are read.</summary>
/// <param name="Name">
/// Name in the file, for example <c>blk.0.ffn_down.weight</c>. It is untrusted text.
/// </param>
/// <param name="Dimensions">One to four sizes. The first is the row length.</param>
/// <param name="Type">How the weights are stored.</param>
/// <param name="ByteLength">Size in the file, without padding.</param>
/// <param name="Offset">Start of the weights, counted from the first weight block in the file.</param>
public sealed record GgufTensor(
    string Name,
    IReadOnlyList<ulong> Dimensions,
    GgufTensorType Type,
    ulong ByteLength,
    ulong Offset);
