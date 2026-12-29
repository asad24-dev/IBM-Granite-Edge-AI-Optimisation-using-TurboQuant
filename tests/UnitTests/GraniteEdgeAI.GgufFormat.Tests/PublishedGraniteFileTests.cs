using System.Text.Json;

namespace GraniteEdgeAI.GgufFormat.Tests;

/// <summary>
/// Compares this reader with the separate Python reader on the published Granite
/// files. Set GRANITE_GGUF_HEADERS to a folder with the files, or with copies of
/// their first 4,000,000 bytes.
/// </summary>
[TestClass]
[TestCategory("RequiresGgufHeaders")]
public sealed class PublishedGraniteFileTests
{
    [TestMethod]
    public void TryRead_PublishedFiles_MatchesThePythonReader()
    {
        string? folder = Environment.GetEnvironmentVariable("GRANITE_GGUF_HEADERS");
        if (string.IsNullOrEmpty(folder))
        {
            Assert.Inconclusive("GRANITE_GGUF_HEADERS is not set.");
        }

        Dictionary<string, JsonElement> facts = LoadModels("memory-tool-facts.json");
        Dictionary<string, JsonElement> files = LoadModels("memory-tool-files.json");
        Assert.HasCount(11, facts);
        foreach ((string name, JsonElement model) in facts)
        {
            using FileStream stream = File.OpenRead(Path.Combine(folder, name));
            Assert.IsTrue(GgufHeaderReader.TryRead(stream, out GgufHeader? header, out GgufHeaderProblem problem), $"{name}: {problem}");
            Assert.IsTrue(GraniteHybridShape.TryCreate(header, out GraniteHybridShape? shape), name);

            JsonElement expected = model.GetProperty("facts");
            (string Key, long Actual)[] values =
            [
                ("embedding", shape.EmbeddingLength),
                ("heads", shape.HeadCount),
                ("head_dimension", shape.HeadDimension),
                ("attention_layers", shape.AttentionLayerCount),
                ("kv_heads", shape.KeyValueHeadCount),
                ("recurrent_layers", shape.RecurrentLayerCount),
                ("state_size", shape.StateSize),
                ("conv_width", shape.ConvolutionWidth),
                ("inner", shape.InnerSize),
                ("groups", shape.GroupCount),
                ("vocabulary", shape.VocabularySize),
                ("tensor_count", header.Tensors.Count),
                ("weight_bytes", (long)header.WeightBytes),
                ("repack_bytes", header.Tensors.Where(IsCopied).Sum(tensor => (long)tensor.ByteLength)),
            ];
            foreach ((string key, long actual) in values)
            {
                Assert.AreEqual(expected.GetProperty(key).GetInt64(), actual, $"{name}: {key}");
            }

            // The published size was not used by either reader.
            Assert.AreEqual(files[name].GetProperty("bytes").GetUInt64(), header.RequiredFileLength, name);
        }
    }

    /// <summary>
    /// The rule of the Python calculator for weights that the engine copies. It
    /// depends on the name, type and dimensions of every block.
    /// </summary>
    private static bool IsCopied(GgufTensor tensor) =>
        tensor.Type is GgufTensorType.Q4_K or GgufTensorType.Q4_0
        && tensor.Dimensions.Count is 2 or 3
        && tensor.Dimensions[1] % 8 == 0
        && tensor.Name != "token_embd.weight";

    private static Dictionary<string, JsonElement> LoadModels(string file)
    {
        string json = File.ReadAllText(Path.Combine(AppContext.BaseDirectory, file));
        return JsonSerializer.Deserialize<JsonElement>(json).GetProperty("models").EnumerateArray()
            .ToDictionary(model => model.GetProperty("filename").GetString()!, StringComparer.Ordinal);
    }
}
