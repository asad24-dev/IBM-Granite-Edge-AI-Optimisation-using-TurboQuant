namespace GraniteEdgeAI.GgufFormat;

/// <summary>
/// Weight types whose sizes were checked for this project. The numbers are the type
/// identifiers stored in a GGUF file.
/// </summary>
#pragma warning disable CA1707 // These are the names used by the file format.
public enum GgufTensorType
{
    F32 = 0,
    F16 = 1,
    Q4_0 = 2,
    Q4_1 = 3,
    Q8_0 = 8,
    Q2_K = 10,
    Q3_K = 11,
    Q4_K = 12,
    Q5_K = 13,
    Q6_K = 14,
}
#pragma warning restore CA1707

internal static class GgufTensorTypes
{
    /// <summary>
    /// Weights are stored in fixed blocks, so a size is a number of blocks times
    /// the bytes in one block.
    /// </summary>
    internal static bool TryGetBlock(uint typeId, out ulong weights, out ulong bytes)
    {
        (weights, bytes) = (GgufTensorType)typeId switch
        {
            GgufTensorType.F32 => (1UL, 4UL),
            GgufTensorType.F16 => (1UL, 2UL),
            GgufTensorType.Q4_0 => (32UL, 18UL),
            GgufTensorType.Q4_1 => (32UL, 20UL),
            GgufTensorType.Q8_0 => (32UL, 34UL),
            GgufTensorType.Q2_K => (256UL, 84UL),
            GgufTensorType.Q3_K => (256UL, 110UL),
            GgufTensorType.Q4_K => (256UL, 144UL),
            GgufTensorType.Q5_K => (256UL, 176UL),
            GgufTensorType.Q6_K => (256UL, 210UL),
            _ => (0UL, 0UL),
        };
        return weights != 0;
    }
}
