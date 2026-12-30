using System.Diagnostics.CodeAnalysis;
using GraniteEdgeAI.GgufFormat;
using GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;

namespace GraniteEdgeAI.MemoryForecast;

/// <summary>What the calculator needs to know about one model file.</summary>
internal sealed record HybridModelFile(HybridModelFacts Facts, HybridWeights Weights)
{
    /// <summary>Reads the header only, never the weights.</summary>
    /// <param name="path">The model file.</param>
    /// <param name="headerOnly">Accept a file that was cut after its header.</param>
    /// <param name="model">The facts, or null when there is a problem.</param>
    /// <param name="problem">Why the file cannot be used, or an empty text.</param>
    internal static bool TryRead(
        string path,
        bool headerOnly,
        [NotNullWhen(true)] out HybridModelFile? model,
        out string problem)
    {
        model = null;
        try
        {
            // Another program may still be downloading or using the file.
            using FileStream stream = new(
                path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
            if (!GgufHeaderReader.TryRead(stream, out GgufHeader? header, out GgufHeaderProblem headerProblem))
            {
                problem = $"the header cannot be used ({headerProblem})";
                return false;
            }

            if (!headerOnly && (ulong)stream.Length < header.RequiredFileLength)
            {
                problem = "the file is incomplete";
                return false;
            }

            return TryMap(header, out model, out problem);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            problem = "the file cannot be opened";
            return false;
        }
    }

    /// <summary>Maps the file format to the calculator, which does not know the format.</summary>
    internal static bool TryMap(
        GgufHeader header,
        [NotNullWhen(true)] out HybridModelFile? model,
        out string problem)
    {
        model = null;
        if (!GraniteHybridShape.TryCreate(header, out GraniteHybridShape? shape))
        {
            problem = "not a Granite 4.0 hybrid model in one file";
            return false;
        }

        if (HybridWeights.FromBlocks([.. header.Tensors.Select(MapBlock)]) is not { } weights)
        {
            problem = "its weights are stored in a way that was not checked";
            return false;
        }

        model = new HybridModelFile(MapShape(shape), weights);
        problem = string.Empty;
        return true;
    }

    private static HybridModelFacts MapShape(GraniteHybridShape shape) => new()
    {
        EmbeddingLength = shape.EmbeddingLength,
        HeadCount = shape.HeadCount,
        KeyValueHeadCount = shape.KeyValueHeadCount,
        AttentionLayerCount = shape.AttentionLayerCount,
        RecurrentLayerCount = shape.RecurrentLayerCount,
        StateSize = shape.StateSize,
        ConvolutionWidth = shape.ConvolutionWidth,
        InnerSize = shape.InnerSize,
        GroupCount = shape.GroupCount,
        VocabularySize = shape.VocabularySize,
    };

    internal static HybridWeightBlock MapBlock(GgufTensor tensor)
    {
        // The engine ignores sizes of 1 at the end when it decides on a second copy.
        int dimensions = tensor.Dimensions.Count;
        while (dimensions > 1 && tensor.Dimensions[dimensions - 1] == 1)
        {
            dimensions--;
        }

        return new HybridWeightBlock(
            MapType(tensor.Type),
            dimensions,
            tensor.Dimensions.Count > 1 ? tensor.Dimensions[1] : 1,
            tensor.ByteLength,
            tensor.Name == "token_embd.weight");
    }

    /// <summary>The numbers of the two lists differ, so a cast would give the wrong type.</summary>
    internal static HybridWeightType MapType(GgufTensorType type) => type switch
    {
        GgufTensorType.F32 => HybridWeightType.F32,
        GgufTensorType.F16 => HybridWeightType.F16,
        GgufTensorType.Q4_0 => HybridWeightType.Q4_0,
        GgufTensorType.Q4_1 => HybridWeightType.Q4_1,
        GgufTensorType.Q8_0 => HybridWeightType.Q8_0,
        GgufTensorType.Q2_K => HybridWeightType.Q2_K,
        GgufTensorType.Q3_K => HybridWeightType.Q3_K,
        GgufTensorType.Q4_K => HybridWeightType.Q4_K,
        GgufTensorType.Q5_K => HybridWeightType.Q5_K,
        GgufTensorType.Q6_K => HybridWeightType.Q6_K,
        _ => HybridWeightType.Unspecified
    };
}
