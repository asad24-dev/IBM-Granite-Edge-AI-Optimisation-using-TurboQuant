namespace GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;

/// <summary>One block of weights in a model file.</summary>
/// <param name="Type">How the weights are stored.</param>
/// <param name="DimensionCount">Number of dimensions.</param>
/// <param name="RowCount">Size of the second dimension, or 1 when there is only one.</param>
/// <param name="Bytes">Size in the file.</param>
/// <param name="IsWordTable">True for the table that turns tokens into vectors.</param>
internal readonly record struct HybridWeightBlock(
    HybridWeightType Type,
    int DimensionCount,
    ulong RowCount,
    ulong Bytes,
    bool IsWordTable)
{
    /// <summary>
    /// Whether the engine makes a second copy of this block in a faster layout, on a
    /// processor with AVX2 and without AVX-512. The Q4_K rule was seen in measured
    /// runs. The Q4_0 rule comes from the engine's source and has not been measured.
    /// </summary>
    internal bool HasSecondCopy =>
        Type is HybridWeightType.Q4_K or HybridWeightType.Q4_0
        && DimensionCount is 2 or 3
        && RowCount % 8 == 0;
}
