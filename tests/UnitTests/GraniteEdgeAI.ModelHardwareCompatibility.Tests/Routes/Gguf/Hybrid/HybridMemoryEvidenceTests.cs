using System.Text.Json;
using GraniteEdgeAI.ModelHardwareCompatibility.Core.Domain;
using GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;
using static GraniteEdgeAI.ModelHardwareCompatibility.Tests.Routes.Gguf.Hybrid.HybridEvidence;

namespace GraniteEdgeAI.ModelHardwareCompatibility.Tests.Routes.Gguf.Hybrid;

/// <summary>Compares the calculator with saved runs, the engine and the Python script.</summary>
[TestClass]
public sealed class HybridMemoryEvidenceTests
{
    [TestMethod]
    public void TryEstimate_ElevenFiles_MatchesThePythonCalculator()
    {
        int compared = 0;
        foreach (JsonElement model in Load("memory-tool-facts.json").GetProperty("models").EnumerateArray())
        {
            foreach (JsonElement prediction in model.GetProperty("predictions").EnumerateArray())
            {
                HybridMemoryEstimate estimate = Estimate(FileName(model), Settings(
                    prediction.GetProperty("context").GetInt32(),
                    prediction.GetProperty("ubatch").GetInt32(),
                    secondCopy: prediction.GetProperty("repack").GetBoolean()));

                JsonElement expected = prediction.GetProperty("mib");
                foreach ((string name, ByteCount size) in new[]
                {
                    ("weights", estimate.Weights),
                    ("repack", estimate.SecondCopy),
                    ("attention_cache", estimate.AttentionCache),
                    ("recurrent_state", estimate.RecurrentState),
                    ("compute", estimate.ComputeBuffer),
                    ("output", estimate.OutputBuffer),
                    ("scheduler", estimate.Bookkeeping),
                    ("private_after_load", estimate.PrivateMemory),
                    ("working_set_after_load", estimate.RamAfterLoading),
                    ("file_pages_still_read", estimate.WeightsStillRead),
                })
                {
                    Assert.AreEqual(
                        expected.GetProperty(name).GetDouble(), Mib(size), 0.0051, $"{FileName(model)} {name}");
                }

                compared++;
            }
        }

        Assert.AreEqual(22, compared);
    }

    [TestMethod]
    public void TryEstimate_ComputeBuffer_MatchesTheEngineAtEveryCheckedSetting()
    {
        JsonElement[] sizes = [.. Load("compute-sizes.json").GetProperty("sizes").EnumerateArray()];
        foreach (JsonElement size in sizes)
        {
            HybridMemoryEstimate estimate = Estimate(FileName(size), Settings(
                size.GetProperty("context").GetInt32(),
                size.GetProperty("ubatch").GetInt32(),
                size.GetProperty("flash").GetBoolean()));

            Assert.AreEqual(
                size.GetProperty("compute_mib").GetDouble(), Mib(estimate.ComputeBuffer), 0.0051, size.ToString());
        }

        Assert.HasCount(36, sizes);
    }

    [TestMethod]
    public void TryEstimate_MeasuredSessions_IsWithinFiveMebibytes()
    {
        Dictionary<string, string> files = new()
        {
            ["Q2"] = "granite-4.0-h-micro-Q2_K.gguf",
            ["Q3"] = MicroQ3,
            ["H1B"] = "granite-4.0-h-1b-Q4_K_M.gguf",
            ["H1B-Q5"] = "granite-4.0-h-1b-Q5_K_M.gguf",
            ["H350M"] = "granite-4.0-h-350m-Q4_K_M.gguf",
        };
        List<Dictionary<string, string>> sessions = LoadRows("sessions.csv");
        foreach (Dictionary<string, string> session in sessions)
        {
            // A profile is a file and a context, for example H1B-Q5-4096.
            string profile = session["profile"];
            int split = profile.LastIndexOf('-');
            HybridMemoryEstimate estimate = Estimate(files[profile[..split]], Settings(
                (int)Number(profile[(split + 1)..]),
                (int)Number(session["ubatch"]),
                session["flash"] == "True",
                session["repack"] == "True"));

            string run = $"run {session["run"]} {profile}";
            Assert.AreEqual(Number(session["private_measured"]), Mib(estimate.PrivateMemory), 5, run);
            Assert.AreEqual(Number(session["working_set_measured"]), Mib(estimate.RamAfterLoading), 5, run);
        }

        Assert.HasCount(87, sessions);
    }

    [TestMethod]
    [DataRow("Q2", "granite-4.0-h-micro-Q2_K.gguf", 0)]
    [DataRow("Q3", MicroQ3, 44)]
    [DataRow("H1B", "granite-4.0-h-1b-Q4_K_M.gguf", 186)]
    [DataRow("H350M", "granite-4.0-h-350m-Q4_K_M.gguf", 150)]
    public void FromBlocks_PublishedFile_FindsTheCopiedWeights(string key, string fileName, int copiedBlocks)
    {
        HybridWeightBlock[] blocks =
        [
            .. Load("tensor-inventories.json").GetProperty(key).GetProperty("tensors").EnumerateArray().Select(ReadBlock)
        ];

        Assert.AreEqual(Weights(fileName), HybridWeights.FromBlocks(blocks));
        Assert.AreEqual(copiedBlocks, blocks.Count(block => block.HasSecondCopy));
    }

    private static HybridWeightBlock ReadBlock(JsonElement tensor)
    {
        ulong[] dimensions = [.. tensor.GetProperty("dims").EnumerateArray().Select(size => size.GetUInt64())];
        return new HybridWeightBlock(
            Enum.Parse<HybridWeightType>(tensor.GetProperty("type").GetString()!),
            dimensions.Length,
            dimensions.Length > 1 ? dimensions[1] : 1,
            tensor.GetProperty("bytes").GetUInt64(),
            tensor.GetProperty("name").GetString() == "token_embd.weight");
    }
}
