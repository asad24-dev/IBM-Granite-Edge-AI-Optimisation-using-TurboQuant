namespace GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;

/// <summary>
/// The shape of a Granite 4.0 hybrid model. A few layers use attention and the
/// others keep a recurrent state. The caller must check that the model is a
/// granitehybrid model with the usual head size, embedding length / heads.
/// </summary>
internal sealed record HybridModelFacts
{
    internal required int EmbeddingLength { get; init; }

    internal required int HeadCount { get; init; }

    /// <summary>Cache heads in each attention layer.</summary>
    internal required int KeyValueHeadCount { get; init; }

    internal required int AttentionLayerCount { get; init; }

    internal required int RecurrentLayerCount { get; init; }

    internal required int StateSize { get; init; }

    internal required int ConvolutionWidth { get; init; }

    internal required int InnerSize { get; init; }

    internal required int GroupCount { get; init; }

    internal required int VocabularySize { get; init; }
}
