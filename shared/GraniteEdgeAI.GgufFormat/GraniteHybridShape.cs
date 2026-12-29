using System.Diagnostics.CodeAnalysis;

namespace GraniteEdgeAI.GgufFormat;

/// <summary>
/// The layer facts of a Granite 4.0 hybrid model that decide its memory use. A
/// hybrid model mixes a few attention layers, whose cache grows with the context,
/// with many recurrent layers, whose state has a fixed size.
/// </summary>
public sealed class GraniteHybridShape
{
    private const string Architecture = "granitehybrid";

    private GraniteHybridShape()
    {
    }

    public required int EmbeddingLength { get; init; }

    public required int HeadCount { get; init; }

    /// <summary>Cache heads in each attention layer.</summary>
    public required int KeyValueHeadCount { get; init; }

    public required int AttentionLayerCount { get; init; }

    public required int RecurrentLayerCount { get; init; }

    public required int StateSize { get; init; }

    public required int ConvolutionWidth { get; init; }

    public required int InnerSize { get; init; }

    public required int GroupCount { get; init; }

    /// <summary>Number of tokens in the word list.</summary>
    public required int VocabularySize { get; init; }

    public int HeadDimension => EmbeddingLength / HeadCount;

    /// <summary>
    /// Returns false for another architecture, a model split over several files, a
    /// mixture-of-experts model, and when a value is missing or does not fit the
    /// others. Nothing is guessed.
    /// </summary>
    public static bool TryCreate(GgufHeader header, [NotNullWhen(true)] out GraniteHybridShape? shape)
    {
        ArgumentNullException.ThrowIfNull(header);

        shape = null;
        GgufMetadata metadata = header.Metadata;
        if (!metadata.TryGetText("general.architecture", out string? architecture)
            || architecture != Architecture
            || !IsAbsentOrAtMost("split.count", 1)
            || !IsAbsentOrAtMost(Key("expert_count"), 0)
            || !TryGetCount("embedding_length", out int embedding)
            || !TryGetCount("block_count", out int layers)
            || !TryGetCount("attention.head_count", out int heads)
            || !TryGetCount("ssm.state_size", out int state)
            || !TryGetCount("ssm.conv_kernel", out int convolution)
            || !TryGetCount("ssm.inner_size", out int inner)
            || !TryGetCount("ssm.group_count", out int groups)
            || !metadata.TryGetListLength("tokenizer.ggml.tokens", out ulong vocabulary)
            || !IsCount(vocabulary)
            || !HasWordTable((ulong)embedding, vocabulary)
            || inner != 2L * embedding // the engine requires this
            || embedding % heads != 0
            || !HasStandardHeadSize("attention.key_length", embedding / heads)
            || !HasStandardHeadSize("attention.value_length", embedding / heads)
            || !metadata.TryGetNumbers(Key("attention.head_count_kv"), out IReadOnlyList<ulong>? cacheHeads)
            || cacheHeads.Count != layers)
        {
            return false;
        }

        // Recurrent layers are listed with zero cache heads.
        ulong[] attention = [.. cacheHeads.Where(count => count != 0)];
        if (attention.Length == 0
            || (ulong)heads % attention[0] != 0
            || Array.Exists(attention, count => count != attention[0]))
        {
            return false;
        }

        shape = new GraniteHybridShape
        {
            EmbeddingLength = embedding,
            HeadCount = heads,
            KeyValueHeadCount = (int)attention[0],
            AttentionLayerCount = attention.Length,
            RecurrentLayerCount = layers - attention.Length,
            StateSize = state,
            ConvolutionWidth = convolution,
            InnerSize = inner,
            GroupCount = groups,
            VocabularySize = (int)vocabulary,
        };
        return true;

        static string Key(string name) => $"{Architecture}.{name}";

        static bool IsCount(ulong value) => value is > 0 and <= int.MaxValue;

        bool TryGetCount(string name, out int value)
        {
            bool valid = metadata.TryGetNumber(Key(name), out ulong number) && IsCount(number);
            value = valid ? (int)number : 0;
            return valid;
        }

        bool IsAbsentOrAtMost(string key, ulong most) =>
            !metadata.Contains(key)
            || (metadata.TryGetNumber(key, out ulong number) && number <= most);

        bool HasWordTable(ulong width, ulong words) => header.Tensors.Any(tensor =>
            tensor.Name == "token_embd.weight" && tensor.Dimensions.SequenceEqual([width, words]));

        // A file may override the head size. Granite files do not.
        bool HasStandardHeadSize(string name, int expected) =>
            !metadata.Contains(Key(name))
            || (metadata.TryGetNumber(Key(name), out ulong size) && size == (ulong)expected);
    }
}
