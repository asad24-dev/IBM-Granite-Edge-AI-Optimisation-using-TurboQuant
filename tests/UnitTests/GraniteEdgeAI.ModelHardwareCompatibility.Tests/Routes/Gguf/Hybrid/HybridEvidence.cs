using System.Globalization;
using System.Text.Json;
using GraniteEdgeAI.ModelHardwareCompatibility.Core.Domain;
using GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf;
using GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;

namespace GraniteEdgeAI.ModelHardwareCompatibility.Tests.Routes.Gguf.Hybrid;

/// <summary>Reads the saved files that the calculator is compared with.</summary>
internal static class HybridEvidence
{
    internal const string MicroQ3 = "granite-4.0-h-micro-Q3_K_M.gguf";

    private static readonly Dictionary<string, JsonElement> Models =
        Load("memory-tool-facts.json").GetProperty("models").EnumerateArray()
            .ToDictionary(FileName, model => model.GetProperty("facts"));

    internal static JsonElement Load(string name)
    {
        using JsonDocument document = JsonDocument.Parse(File.ReadAllText(PathOf(name)));
        return document.RootElement.Clone();
    }

    /// <summary>Rows of a simple CSV file, by column name.</summary>
    internal static List<Dictionary<string, string>> LoadRows(string name)
    {
        string[] lines = File.ReadAllLines(PathOf(name));
        string[] columns = lines[0].Split(',');
        return [.. lines.Skip(1).Select(line => columns.Zip(line.Split(',')).ToDictionary(pair => pair.First, pair => pair.Second))];
    }

    internal static string FileName(JsonElement model) => model.GetProperty("filename").GetString()!;

    internal static HybridEngineSettings Settings(
        int context = 4_096,
        int microBatch = 128,
        bool flash = false,
        bool secondCopy = true) => new()
        {
            Platform = HybridPlatform.AtomicBot519f0c59Avx2,
            Context = ContextTokenCount.FromTokens(context),
            MicroBatch = microBatch,
            KvCache = GgufKvCacheFormat.F16,
            FlashAttention = flash,
            SecondCopy = secondCopy,
        };

    internal static HybridMemoryEstimate Estimate(string fileName, HybridEngineSettings settings)
    {
        Assert.IsTrue(
            HybridMemoryEstimator.TryEstimate(
                Facts(fileName), Weights(fileName), settings, out HybridMemoryEstimate? estimate, out HybridMemoryProblem problem),
            $"{fileName}: {problem}");
        Assert.AreEqual(HybridMemoryProblem.None, problem);
        return estimate;
    }

    internal static double Mib(ByteCount size) => size.Bytes / 1024.0 / 1024.0;

    internal static double Number(string text) => double.Parse(text, CultureInfo.InvariantCulture);

    /// <summary>The model file of a saved run. A profile is a file and a context, such as H1B-Q5-4096.</summary>
    internal static string FileOf(Dictionary<string, string> run) =>
        run["profile"][..run["profile"].LastIndexOf('-')] switch
        {
            "Q2" => "granite-4.0-h-micro-Q2_K.gguf",
            "Q3" => MicroQ3,
            "H1B" => "granite-4.0-h-1b-Q4_K_M.gguf",
            "H1B-Q5" => "granite-4.0-h-1b-Q5_K_M.gguf",
            "H350M" => "granite-4.0-h-350m-Q4_K_M.gguf",
            string other => throw new InvalidDataException(other)
        };

    internal static HybridEngineSettings SettingsOf(Dictionary<string, string> run) => Settings(
        (int)Number(run["profile"].Split('-')[^1]),
        (int)Number(run["ubatch"]),
        run["flash"] == "True",
        run["repack"] == "True");

    internal static HybridModelFacts Facts(string fileName)
    {
        JsonElement facts = Models[fileName];
        return new HybridModelFacts
        {
            EmbeddingLength = Value("embedding"),
            HeadCount = Value("heads"),
            KeyValueHeadCount = Value("kv_heads"),
            AttentionLayerCount = Value("attention_layers"),
            RecurrentLayerCount = Value("recurrent_layers"),
            StateSize = Value("state_size"),
            ConvolutionWidth = Value("conv_width"),
            InnerSize = Value("inner"),
            GroupCount = Value("groups"),
            VocabularySize = Value("vocabulary"),
        };

        int Value(string name) => facts.GetProperty(name).GetInt32();
    }

    internal static HybridWeights Weights(string fileName)
    {
        JsonElement facts = Models[fileName];
        return new HybridWeights(
            facts.GetProperty("tensor_count").GetInt32(), Size("weight_bytes"), Size("repack_bytes"));

        ByteCount Size(string name) => ByteCount.FromBytes(facts.GetProperty(name).GetUInt64());
    }

    private static string PathOf(string name) => Path.Combine(AppContext.BaseDirectory, "Evidence", name);
}
