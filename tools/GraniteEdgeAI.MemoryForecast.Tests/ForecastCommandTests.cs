using System.Globalization;
using System.Text.Json;
using GraniteEdgeAI.GgufFormat;
using GraniteEdgeAI.GgufFormat.Tests;
using GraniteEdgeAI.ModelHardwareCompatibility.Core.Domain;
using GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;

namespace GraniteEdgeAI.MemoryForecast.Tests;

[TestClass]
public sealed class ForecastCommandTests
{
    private const string AppSettings = "--chat 38,3238:100";
    private const string OtherSettings = "--chat 38,3238:100 --ubatch-size 64 --flash-attn on";
    private const string OneCheckpoint = "--chat 38,3238:100 --ctx-checkpoints 1";

    private readonly string _folder = Directory.CreateTempSubdirectory("memory-forecast-").FullName;

    [TestCleanup]
    public void DeleteFolder() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    /// Builds the header of a published file from its recorded block list, runs the
    /// whole command on it and compares the result with the saved table.
    /// </summary>
    [TestMethod]
    [DataRow("Q2", "granite-4.0-h-micro-Q2_K.gguf", "app-settings.csv", AppSettings)]
    [DataRow("Q3", "granite-4.0-h-micro-Q3_K_M.gguf", "app-settings.csv", AppSettings)]
    [DataRow("H1B", "granite-4.0-h-1b-Q4_K_M.gguf", "app-settings.csv", AppSettings)]
    [DataRow("H350M", "granite-4.0-h-350m-Q4_K_M.gguf", "app-settings.csv", AppSettings)]
    [DataRow("Q3", "granite-4.0-h-micro-Q3_K_M.gguf", "ubatch-64-flash-on.csv", OtherSettings)]
    [DataRow("Q3", "granite-4.0-h-micro-Q3_K_M.gguf", "checkpoint-limit-1.csv", OneCheckpoint)]
    public void Run_PublishedBlockList_GivesTheSavedForecast(string key, string file, string table, string options)
    {
        SaveFile(file, PublishedHeader(key, file).Build());
        string csv = Path.Combine(_folder, "new.csv");

        Result result = Run([_folder, "--header-only", "--csv", csv, .. options.Split(' ')]);

        Assert.AreEqual(ForecastCommand.Success, result.Code, result.Error);
        string saved = File.ReadLines(Evidence(table)).Single(line => line.StartsWith(file, StringComparison.Ordinal));
        Assert.AreEqual(saved, File.ReadAllLines(csv)[1]);
    }

    /// <summary>The other published files have no recorded block list, but their totals are known.</summary>
    [TestMethod]
    [DataRow("app-settings.csv", AppSettings)]
    [DataRow("ubatch-64-flash-on.csv", OtherSettings)]
    [DataRow("checkpoint-limit-1.csv", OneCheckpoint)]
    public void WriteCsv_ElevenPublishedFiles_GivesTheSavedTable(string table, string text)
    {
        ForecastOptions options = ForecastOptions.Parse(["models", .. text.Split(' ')]);
        ForecastRow[] rows =
        [
            .. Load("memory-tool-facts.json").GetProperty("models").EnumerateArray()
                .Select(model => Forecast(model, options))
                .OrderBy(row => row.File, StringComparer.OrdinalIgnoreCase)
        ];
        using StringWriter csv = new();
        ForecastTable.WriteCsv(csv, options, rows);

        Assert.HasCount(11, rows);
        Assert.AreEqual(File.ReadAllText(Evidence(table)).ReplaceLineEndings("\n"), csv.ToString());
    }

    [TestMethod]
    public void SavedForecast_RamAfterLoading_IsTheCalculatorColumnOfTheToolComparison()
    {
        Dictionary<string, string> compared = File.ReadLines(Evidence("comparison.csv")).Skip(1)
            .Select(line => line.Split(',')).ToDictionary(fields => fields[0], fields => fields[3]);
        string[][] saved = [.. File.ReadLines(Evidence("app-settings.csv")).Skip(1).Select(line => line.Split(','))];

        Assert.HasCount(11, saved);
        foreach (string[] fields in saved)
        {
            // The comparison has one decimal.
            decimal expected = decimal.Parse(compared[fields[0]], CultureInfo.InvariantCulture);
            Assert.AreEqual(expected, decimal.Parse(fields[16], CultureInfo.InvariantCulture), 0.06m, fields[0]);
        }
    }

    [TestMethod]
    public void Run_OneFile_PrintsTheTable()
    {
        CultureInfo before = CultureInfo.CurrentCulture;
        CultureInfo.CurrentCulture = new CultureInfo("de-DE");
        try
        {
            SaveFile("model.gguf", PublishedHeader("Q3", "granite-4.0-h-micro-Q3_K_M.gguf").Build());
            Result result = Run([Path.Combine(_folder, "model.gguf"), "--header-only", "--chat", "38,3238:100"]);

            string[] lines = result.Output.ReplaceLineEndings("\n").Split('\n');
            Assert.AreEqual(
                "Context 4,096, micro-batch 128, flash attention off, second copy on, at most 32 checkpoints. Sizes in MiB.",
                lines[0]);
            Assert.AreEqual("File        Private   In RAM   Needed  This chat  Any chat", lines[2]);
            Assert.AreEqual("model.gguf      654    1,994    1,782       +174    +1,213", lines[3]);
        }
        finally
        {
            CultureInfo.CurrentCulture = before;
        }
    }

    [TestMethod]
    public void Run_FilesWithoutForecast_SaysWhyAndStillShowsTheOthers()
    {
        byte[] published = PublishedHeader("Q3", "granite-4.0-h-micro-Q3_K_M.gguf").Build();
        SaveFile("a-good.gguf", published);
        SaveFile("b-cut.gguf", published[..5_000]);
        SaveFile("c-text.gguf", "not a model"u8.ToArray());
        SaveFile("d-small.gguf", GgufFileBuilder.CreateHybrid().Build());
        SaveFile("e-other.gguf", GgufFileBuilder.CreateHybrid().Without("general.architecture").Build());
        SaveFile("f-table.gguf", PublishedHeader("Q3", "granite-4.0-h-micro-Q3_K_M.gguf", q4WordTable: true).Build());

        Result result = Run([_folder, Path.Combine(_folder, "missing.gguf"), "--header-only"]);

        Assert.AreEqual(ForecastCommand.NotSure, result.Code);
        Assert.Contains("a-good.gguf       654    1,994    1,782    +1,213", result.Output);
        Assert.Contains("b-cut.gguf    Not sure: the header cannot be used (Truncated)", result.Output);
        Assert.Contains("c-text.gguf   Not sure: the header cannot be used (NotGguf)", result.Output);
        Assert.Contains("d-small.gguf  Not sure: a model size that was not checked", result.Output);
        Assert.Contains("e-other.gguf  Not sure: not a Granite 4.0 hybrid model in one file", result.Output);
        Assert.Contains("f-table.gguf  Not sure: its weights are stored in a way that was not checked", result.Output);
        Assert.Contains("missing.gguf  Not sure: the file cannot be opened", result.Output);
    }

    [TestMethod]
    [DataRow("--ctx-size 1024", "settings that were not checked")]
    [DataRow("--ubatch-size 512", "settings that were not checked")]
    [DataRow("--ctx-checkpoints 33", "settings that were not checked")]
    [DataRow("--chat 38,4000:100", "the chat does not fit in the context")]
    public void Run_SettingsWithoutForecast_SaysWhy(string options, string problem)
    {
        SaveFile("model.gguf", PublishedHeader("Q3", "granite-4.0-h-micro-Q3_K_M.gguf").Build());

        Result result = Run([_folder, "--header-only", .. options.Split(' ')]);

        Assert.AreEqual(ForecastCommand.NotSure, result.Code);
        Assert.Contains($"model.gguf  Not sure: {problem}", result.Output);
    }

    [TestMethod]
    public void Run_FileWithoutItsWeights_IsIncomplete()
    {
        byte[] header = GgufFileBuilder.CreateHybrid().Build();
        Assert.IsTrue(GgufHeaderReader.TryRead(new MemoryStream(header), out GgufHeader? read, out _));
        int length = (int)read.RequiredFileLength;
        SaveFile("complete.gguf", [.. header, .. new byte[length - header.Length]]);
        SaveFile("partial.gguf", [.. header, .. new byte[length - header.Length - 1]]);

        Result result = Run([_folder]);

        Assert.Contains("complete.gguf  Not sure: a model size that was not checked", result.Output);
        Assert.Contains("partial.gguf   Not sure: the file is incomplete", result.Output);
    }

    [TestMethod]
    public void Run_ExistingCsv_IsNotReplaced()
    {
        SaveFile("model.gguf", GgufFileBuilder.CreateHybrid().Build());
        string csv = Path.Combine(_folder, "old.csv");
        File.WriteAllText(csv, "keep");

        Result result = Run([_folder, "--csv", csv]);

        Assert.AreEqual(ForecastCommand.WrongUse, result.Code);
        Assert.AreEqual("keep", File.ReadAllText(csv));
        Assert.AreEqual(string.Empty, result.Output);
    }

    [TestMethod]
    public void WriteCsv_FileNameWithComma_IsQuotedAndSizesStayEmpty()
    {
        using StringWriter csv = new();
        ForecastTable.WriteCsv(csv, ForecastOptions.Parse(["x"]), [new ForecastRow("a,\"b\".gguf", null, "no")]);

        Assert.EndsWith("\n\"a,\"\"b\"\".gguf\",4096,128,False,True,32,,,,,,,,,,,,,,,,no\n", csv.ToString());
    }

    [TestMethod]
    public void MapType_EveryType_KeepsItsName()
    {
        foreach (GgufTensorType type in Enum.GetValues<GgufTensorType>())
        {
            Assert.AreEqual(type.ToString(), HybridModelFile.MapType(type).ToString());
        }

        Assert.AreEqual(HybridWeightType.Unspecified, HybridModelFile.MapType((GgufTensorType)99));
    }

    [TestMethod]
    public void Parse_AllOptions_AreUsed()
    {
        ForecastOptions options = ForecastOptions.Parse(
        [
            "a", "--ctx-size", "8192", "--ubatch-size", "64", "--flash-attn", "on", "--no-repack",
            "--ctx-checkpoints", "0", "--chat", "0,40:10,20:5", "--header-only", "--csv", "out", "b",
        ]);

        CollectionAssert.AreEqual(new[] { "a", "b" }, options.Paths);
        Assert.AreEqual(8_192, options.Settings.Context.Tokens);
        Assert.AreEqual(64, options.Settings.MicroBatch);
        Assert.IsTrue(options.Settings.FlashAttention);
        Assert.IsFalse(options.Settings.SecondCopy);
        Assert.AreEqual(0, options.CheckpointLimit);
        Assert.IsTrue(options.HeaderOnly);
        Assert.AreEqual("out", options.CsvPath);
        Assert.AreEqual("0,40:10,20:5", options.ChatText);

        // The engine holds 49 tokens after the first answer. The next message starts 2 later.
        CollectionAssert.AreEqual(
            new HybridChatRequest[] { new(40, 0, 0, 10), new(71, 51, 49, 5) }, options.Chat.ToArray());
    }

    [TestMethod]
    [DataRow("")]
    [DataRow("--header-only")]
    [DataRow("a --unknown")]
    [DataRow("a --ctx-size")]
    [DataRow("a --ctx-size 0")]
    [DataRow("a --ctx-size -4096")]
    [DataRow("a --ctx-size 4,096")]
    [DataRow("a --ctx-size 99999999999")]
    [DataRow("a --flash-attn auto")]
    [DataRow("a --chat 38")]
    [DataRow("a --chat 38,10")]
    [DataRow("a --chat 38,10:5:3")]
    [DataRow("a --chat 38,10:0")]
    [DataRow("a --chat 38,0:5")]
    [DataRow("a --chat 0,1:1")]
    [DataRow("a --csv --header-only")]
    public void Run_WrongCommandLine_ShowsTheUsage(string text)
    {
        Result result = Run(text.Split(' ', StringSplitOptions.RemoveEmptyEntries));

        Assert.AreEqual(ForecastCommand.WrongUse, result.Code);
        Assert.Contains(ForecastOptions.Usage, result.Error);
        Assert.AreEqual(string.Empty, result.Output);
    }

    [TestMethod]
    public void Run_EmptyFolder_IsWrongUse() => Assert.AreEqual(ForecastCommand.WrongUse, Run([_folder]).Code);

    [TestMethod]
    [DataRow("", "x.csv")]
    [DataRow(" ", "x.csv")]
    [DataRow("a", "")]
    [DataRow("a", " ")]
    public void Run_EmptyPath_IsWrongUse(string path, string csv) =>
        Assert.AreEqual(ForecastCommand.WrongUse, Run([path, "--csv", csv]).Code);

    [TestMethod]
    public void Run_CsvIsAFolder_IsWrongUse()
    {
        SaveFile("model.gguf", GgufFileBuilder.CreateHybrid().Build());

        Assert.AreEqual(ForecastCommand.WrongUse, Run([_folder, "--csv", _folder]).Code);
    }

    [TestMethod]
    public void Run_SameNameInTwoFolders_ShowsThePaths()
    {
        string other = Directory.CreateDirectory(Path.Combine(_folder, "other")).FullName;
        SaveFile("model.gguf", GgufFileBuilder.CreateHybrid().Build());
        SaveFile("notes.txt", "not listed"u8.ToArray());
        SaveFile(Path.Combine("other", "Model.gguf"), GgufFileBuilder.CreateHybrid().Build());

        Result result = Run([_folder, other]);

        Assert.Contains(Path.Combine(_folder, "model.gguf"), result.Output);
        Assert.Contains(Path.Combine(other, "Model.gguf"), result.Output);
        Assert.DoesNotContain("notes.txt", result.Output);
    }

    [TestMethod]
    public void Run_OddFileNames_AreMadeSafe()
    {
        SaveFile("=1+1.gguf", GgufFileBuilder.CreateHybrid().Build());
        SaveFile("a\u009b\u202eb.gguf", GgufFileBuilder.CreateHybrid().Build());
        string csv = Path.Combine(_folder, "new.csv");

        Result result = Run([_folder, "--csv", csv]);

        Assert.Contains("a??b.gguf", result.Output);
        string[] lines = File.ReadAllLines(csv);
        Assert.StartsWith("'=1+1.gguf,", lines[1]);
        Assert.StartsWith("a??b.gguf,", lines[2]);
    }

    [TestMethod]
    public void Run_FileOpenForWriting_IsStillRead()
    {
        SaveFile("model.gguf", GgufFileBuilder.CreateHybrid().Build());
        using FileStream download = new(
            Path.Combine(_folder, "model.gguf"), FileMode.Open, FileAccess.Write, FileShare.ReadWrite);

        Assert.Contains("the file is incomplete", Run([_folder]).Output);
    }

    [TestMethod]
    public void Run_OtherSettingsWithoutChat_AreShown()
    {
        SaveFile("model.gguf", PublishedHeader("Q3", "granite-4.0-h-micro-Q3_K_M.gguf").Build());
        string csv = Path.Combine(_folder, "new.csv");

        Result result = Run([_folder, "--header-only", "--no-repack", "--flash-attn", "on", "--csv", csv]);

        Assert.Contains("flash attention on, second copy off", result.Output);
        Assert.DoesNotContain("This chat", result.Output);
        string[] fields = File.ReadAllLines(csv)[1].Split(',');
        CollectionAssert.AreEqual(new[] { "True", "False" }, fields[3..5]);
        Assert.AreEqual("0.00", fields[7]);
        CollectionAssert.AreEqual(new[] { string.Empty, string.Empty }, fields[18..20]);
    }

    [TestMethod]
    public void MapBlock_SizesOfOneAtTheEnd_AreIgnored()
    {
        static HybridWeightBlock Map(params ulong[] sizes) =>
            HybridModelFile.MapBlock(new GgufTensor("blk.0.ffn_down.weight", sizes, GgufTensorType.Q4_K, 2_304, 0));

        Assert.AreEqual(Map(512, 8), Map(512, 8, 1, 1));
        Assert.AreEqual(1, Map(512, 1).DimensionCount);
        Assert.AreEqual(4, Map(512, 8, 1, 2).DimensionCount);
    }

    [TestMethod]
    public void Parse_LongChats_AreLimited()
    {
        static string Chat(int turns, string turn) => "38," + string.Join(',', Enumerable.Repeat(turn, turns));

        Assert.HasCount(3_000, ForecastOptions.Parse(["a", "--chat", Chat(3_000, "100000:100000")]).Chat);
        Assert.ThrowsExactly<FormatException>(() => ForecastOptions.Parse(["a", "--chat", Chat(3_001, "1:1")]));
    }

    [TestMethod]
    [DataRow("--help")]
    [DataRow("-h")]
    [DataRow("model.gguf --help")]
    public void Run_Help_ShowsTheUsage(string text)
    {
        Result result = Run(text.Split(' '));

        Assert.AreEqual(ForecastCommand.Success, result.Code);
        Assert.Contains(ForecastOptions.Usage, result.Output);
    }

    private static Result Run(string[] arguments)
    {
        using StringWriter output = new();
        using StringWriter error = new();
        int code = ForecastCommand.Run(arguments, output, error);
        return new Result(code, output.ToString(), error.ToString());
    }

    private void SaveFile(string name, byte[] content) => File.WriteAllBytes(Path.Combine(_folder, name), content);

    private static string Evidence(string name) => Path.Combine(AppContext.BaseDirectory, "Evidence", name);

    private static JsonElement Load(string name)
    {
        using JsonDocument document = JsonDocument.Parse(File.ReadAllText(Evidence(name)));
        return document.RootElement.Clone();
    }

    private static JsonElement Facts(string file) => Load("memory-tool-facts.json").GetProperty("models")
        .EnumerateArray().Single(model => model.GetProperty("filename").GetString() == file).GetProperty("facts");

    /// <summary>The header of a published file, with empty words and, if asked, a Q4_K word table.</summary>
    private static GgufFileBuilder PublishedHeader(string key, string file, bool q4WordTable = false)
    {
        JsonElement facts = Facts(file);
        int attention = Value("attention_layers");
        int layers = attention + Value("recurrent_layers");
        GgufFileBuilder builder = new GgufFileBuilder()
            .Text("general.architecture", "granitehybrid")
            .Number("granitehybrid.block_count", (uint)layers)
            .Number("granitehybrid.embedding_length", (uint)Value("embedding"))
            .Number("granitehybrid.attention.head_count", (uint)Value("heads"))
            .Numbers(
                "granitehybrid.attention.head_count_kv",
                [.. Enumerable.Range(0, layers).Select(layer => layer < attention ? Value("kv_heads") : 0)])
            .Number("granitehybrid.ssm.state_size", (uint)Value("state_size"))
            .Number("granitehybrid.ssm.conv_kernel", (uint)Value("conv_width"))
            .Number("granitehybrid.ssm.inner_size", (uint)Value("inner"))
            .Number("granitehybrid.ssm.group_count", (uint)Value("groups"))
            .Texts("tokenizer.ggml.tokens", [.. Enumerable.Repeat(string.Empty, Value("vocabulary"))]);

        ulong offset = 0;
        foreach (JsonElement tensor in Load("tensor-inventories.json").GetProperty(key).GetProperty("tensors").EnumerateArray())
        {
            string name = tensor.GetProperty("name").GetString()!;
            GgufTensorType type = Enum.Parse<GgufTensorType>(tensor.GetProperty("type").GetString()!);
            ulong[] sizes = [.. tensor.GetProperty("dims").EnumerateArray().Select(size => size.GetUInt64())];
            ulong bytes = tensor.GetProperty("bytes").GetUInt64();
            if (q4WordTable && name == "token_embd.weight")
            {
                // Q4_K stores 256 weights in 144 bytes.
                type = GgufTensorType.Q4_K;
                bytes = sizes[0] * sizes[1] / 256 * 144;
            }

            builder.Tensor(name, type, offset, sizes);

            // Blocks start at multiples of 32 bytes.
            offset += (bytes + 31) / 32 * 32;
        }

        return builder;

        int Value(string name) => facts.GetProperty(name).GetInt32();
    }

    private static ForecastRow Forecast(JsonElement model, ForecastOptions options)
    {
        JsonElement facts = model.GetProperty("facts");
        HybridModelFacts shape = new()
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
        HybridWeights weights = new(Value("tensor_count"), Size("weight_bytes"), Size("repack_bytes"));

        Assert.IsTrue(HybridChatForecaster.TryForecast(
            shape, weights, options.Settings, options.CheckpointLimit, options.Chat, out HybridChatForecast? forecast, out _));
        return new ForecastRow(model.GetProperty("filename").GetString()!, forecast, string.Empty);

        int Value(string name) => facts.GetProperty(name).GetInt32();
        ByteCount Size(string name) => ByteCount.FromBytes(facts.GetProperty(name).GetUInt64());
    }

    private sealed record Result(int Code, string Output, string Error);
}
