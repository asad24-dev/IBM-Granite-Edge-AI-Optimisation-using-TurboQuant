namespace GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;

/// <summary>
/// A model size that the rules were checked on, with the part of its compute buffer
/// that does not depend on the context. These parts are what is left of the size that
/// the engine reports, see experiments/processed-results/8gb-windows-laptop/native-compute-sizes.
/// </summary>
/// <param name="Facts">The whole shape, so that a file with any other value is refused.</param>
/// <param name="BlockCount">
/// Number of weight blocks. A model with a separate output table or with experts has more.
/// </param>
/// <param name="FlashOff64">MiB with flash attention off and a micro-batch of 64.</param>
/// <param name="FlashOff128">MiB with flash attention off and a micro-batch of 128.</param>
/// <param name="FlashOn64">MiB with flash attention on and a micro-batch of 64.</param>
/// <param name="FlashOn128">MiB with flash attention on and a micro-batch of 128.</param>
internal sealed record HybridCheckedModel(
    HybridModelFacts Facts,
    int BlockCount,
    decimal FlashOff64,
    decimal FlashOff128,
    decimal FlashOn64,
    decimal FlashOn128)
{
    private static readonly HybridCheckedModel[] All =
    [
        // H-Micro, H-1B and H-350M.
        new(Shape(2_048, heads: 32, cacheHeads: 8, recurrentLayers: 36), 506, 2.25m, 4.5m, 8.8m, 16.05m),
        new(Shape(1_536, heads: 12, cacheHeads: 4, recurrentLayers: 36), 506, 1.75m, 3.5m, 6.65m, 11.73m),
        new(Shape(768, heads: 12, cacheHeads: 4, recurrentLayers: 28), 402, 0.875m, 1.75m, 3.43m, 6.07m),
    ];

    /// <summary>Returns null for a model size that was not checked.</summary>
    internal static HybridCheckedModel? Find(HybridModelFacts facts, HybridWeights weights) =>
        Array.Find(All, model => model.Facts == facts && model.BlockCount == weights.BlockCount);

    /// <summary>The fixed part in MiB, or null for another micro-batch.</summary>
    internal decimal? FixedBuffers(bool flashAttention, int microBatch) => (flashAttention, microBatch) switch
    {
        (false, 64) => FlashOff64,
        (false, 128) => FlashOff128,
        (true, 64) => FlashOn64,
        (true, 128) => FlashOn128,
        _ => null
    };

    private static HybridModelFacts Shape(int embedding, int heads, int cacheHeads, int recurrentLayers) => new()
    {
        EmbeddingLength = embedding,
        HeadCount = heads,
        KeyValueHeadCount = cacheHeads,
        AttentionLayerCount = 4,
        RecurrentLayerCount = recurrentLayers,
        StateSize = 128,
        ConvolutionWidth = 4,
        InnerSize = 2 * embedding,
        GroupCount = 1,
        VocabularySize = 100_352,
    };
}
