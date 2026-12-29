using GraniteEdgeAI.ModelHardwareCompatibility.Core.Domain;
using GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf;
using GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;
using static GraniteEdgeAI.ModelHardwareCompatibility.Tests.Routes.Gguf.Hybrid.HybridEvidence;

namespace GraniteEdgeAI.ModelHardwareCompatibility.Tests.Routes.Gguf.Hybrid;

[TestClass]
public sealed class HybridMemoryEstimatorTests
{
    private static readonly HybridWeightBlock WordTable = new(HybridWeightType.Q6_K, 2, 100_352, 1_000, true);
    private static readonly HybridWeightBlock Copied = new(HybridWeightType.Q4_K, 2, 8, 5, false);
    private static readonly HybridWeightBlock NotCopied = new(HybridWeightType.F32, 1, 1, 101, false);

    [TestMethod]
    public void TryEstimate_WithoutSecondCopy_ChangesOnlyTheCopy()
    {
        HybridMemoryEstimate with = Estimate(MicroQ3, Settings());
        HybridMemoryEstimate without = Estimate(MicroQ3, Settings(secondCopy: false));

        Assert.AreEqual(ByteCount.Zero, without.SecondCopy);
        Assert.AreEqual(with.SecondCopy, with.PrivateMemory.Subtract(without.PrivateMemory));
        Assert.AreEqual(with.SecondCopy, with.RamAfterLoading.Subtract(without.RamAfterLoading));
        Assert.AreEqual(with.SecondCopy, without.WeightsStillRead.Subtract(with.WeightsStillRead));

        // The copy replaces weights in the file, so the needed memory is the same.
        Assert.AreEqual(without.NeededMemory, with.NeededMemory);
    }

    [TestMethod]
    [DataRow(1_024)]
    [DataRow(2_000)]
    [DataRow(4_100)]
    [DataRow(8_448)]
    [DataRow(131_072)]
    public void TryEstimate_UncheckedContext_IsRefused(int context) =>
        AssertRefused(HybridMemoryProblem.UncheckedSettings, settings: Settings(context));

    [TestMethod]
    [DataRow(0)]
    [DataRow(-128)]
    [DataRow(32)]
    [DataRow(96)]
    [DataRow(512)]
    public void TryEstimate_UncheckedMicroBatch_IsRefused(int microBatch) =>
        AssertRefused(HybridMemoryProblem.UncheckedSettings, settings: Settings(microBatch: microBatch));

    [TestMethod]
    public void TryEstimate_OtherCacheFormats_AreRefused()
    {
        foreach (GgufKvCacheFormat format in Enum.GetValues<GgufKvCacheFormat>().Where(format => format != GgufKvCacheFormat.F16))
        {
            AssertRefused(HybridMemoryProblem.UncheckedSettings, settings: Settings() with { KvCache = format });
        }
    }

    [TestMethod]
    [DataRow(0)]
    [DataRow(2)]
    public void TryEstimate_UncheckedPlatform_IsRefused(int platform) =>
        AssertRefused(
            HybridMemoryProblem.UncheckedPlatform,
            settings: Settings() with { Platform = (HybridPlatform)platform });

    [TestMethod]
    public void TryEstimate_AnyOtherShape_IsRefused()
    {
        HybridModelFacts facts = Facts(MicroQ3);
        HybridModelFacts[] models =
        [
            facts with { EmbeddingLength = 2_560 },
            facts with { HeadCount = 1 },
            facts with { KeyValueHeadCount = 4 },
            facts with { AttentionLayerCount = 3 },
            facts with { RecurrentLayerCount = 1 },
            facts with { StateSize = 1 },
            facts with { ConvolutionWidth = 3 },
            facts with { InnerSize = 2_048 },
            facts with { GroupCount = 2 },
            facts with { VocabularySize = 1 },
            facts with { StateSize = int.MaxValue, InnerSize = int.MaxValue },
        ];

        foreach (HybridModelFacts model in models)
        {
            AssertRefused(HybridMemoryProblem.UncheckedModel, model);
        }
    }

    [TestMethod]
    public void TryEstimate_OtherWeights_AreRefused()
    {
        HybridWeights weights = Weights(MicroQ3);
        ByteCount largest = ByteCount.FromBytes(ulong.MaxValue);
        HybridWeights[] others =
        [
            // A separate output table adds a block. Models with experts have 666.
            weights with { BlockCount = 507 },
            weights with { BlockCount = 666 },
            weights with { BlockCount = 402 },
            weights with { Total = ByteCount.Zero, Copied = ByteCount.Zero },
            weights with { Copied = weights.Total.Add(ByteCount.FromBytes(1)) },

            // The parts fit in 64 bits, but the totals do not.
            weights with { Total = largest },
            weights with { Total = largest, Copied = largest },
        ];

        foreach (HybridWeights other in others)
        {
            AssertRefused(HybridMemoryProblem.UncheckedModel, weights: other);
            AssertRefused(HybridMemoryProblem.UncheckedModel, weights: other, settings: Settings(secondCopy: false));
        }
    }

    [TestMethod]
    [DataRow(HybridWeightType.Q4_K, 2, 8UL, true)]
    [DataRow(HybridWeightType.Q4_0, 2, 8UL, true)]
    [DataRow(HybridWeightType.Q4_K, 3, 16UL, true)]
    [DataRow(HybridWeightType.Q4_K, 1, 8UL, false)]
    [DataRow(HybridWeightType.Q4_K, 4, 8UL, false)]
    [DataRow(HybridWeightType.Q4_K, 2, 12UL, false)]
    [DataRow(HybridWeightType.Q4_1, 2, 8UL, false)]
    [DataRow(HybridWeightType.Q8_0, 2, 8UL, false)]
    [DataRow(HybridWeightType.Q5_K, 2, 8UL, false)]
    [DataRow(HybridWeightType.Q6_K, 2, 8UL, false)]
    [DataRow(HybridWeightType.Q3_K, 2, 8UL, false)]
    [DataRow(HybridWeightType.Q2_K, 2, 8UL, false)]
    [DataRow(HybridWeightType.F16, 2, 8UL, false)]
    [DataRow(HybridWeightType.F32, 2, 8UL, false)]
    public void HasSecondCopy_FollowsTheEngineRule(
        object type, int dimensions, ulong rows, bool expected) =>
        Assert.AreEqual(
            expected, new HybridWeightBlock((HybridWeightType)type, dimensions, rows, 1, false).HasSecondCopy);

    [TestMethod]
    public void FromBlocks_ClearWeights_AddsThemUp()
    {
        HybridWeights? weights = HybridWeights.FromBlocks([WordTable, Copied, Copied, NotCopied]);

        Assert.AreEqual(new HybridWeights(4, ByteCount.FromBytes(1_111), ByteCount.FromBytes(10)), weights);
    }

    [TestMethod]
    public void FromBlocks_UnclearWeights_ReturnsNull()
    {
        Assert.IsNull(HybridWeights.FromBlocks([WordTable, NotCopied with { Type = HybridWeightType.Unspecified }]));
        Assert.IsNull(HybridWeights.FromBlocks([WordTable, NotCopied with { Type = (HybridWeightType)99 }]));
        Assert.IsNull(HybridWeights.FromBlocks([WordTable, NotCopied with { Bytes = 0 }]));
        Assert.IsNull(HybridWeights.FromBlocks([WordTable, NotCopied with { RowCount = 0 }]));
        Assert.IsNull(HybridWeights.FromBlocks([WordTable, NotCopied with { DimensionCount = 0 }]));
        Assert.IsNull(HybridWeights.FromBlocks([WordTable, NotCopied with { DimensionCount = 5 }]));
        Assert.IsNull(HybridWeights.FromBlocks([WordTable, NotCopied with { Bytes = ulong.MaxValue }]));
    }

    [TestMethod]
    public void FromBlocks_UncheckedWordTable_ReturnsNull()
    {
        Assert.IsNull(HybridWeights.FromBlocks([]));
        Assert.IsNull(HybridWeights.FromBlocks([Copied, NotCopied]));
        Assert.IsNull(HybridWeights.FromBlocks([WordTable, WordTable]));

        // The engine would copy these, because the table is also used for the output.
        Assert.IsNull(HybridWeights.FromBlocks([WordTable with { Type = HybridWeightType.Q4_K }]));
        Assert.IsNull(HybridWeights.FromBlocks([WordTable with { Type = HybridWeightType.Q4_0 }]));
    }

    private static void AssertRefused(
        HybridMemoryProblem expected,
        HybridModelFacts? facts = null,
        HybridWeights? weights = null,
        HybridEngineSettings? settings = null)
    {
        Assert.IsFalse(HybridMemoryEstimator.TryEstimate(
            facts ?? Facts(MicroQ3),
            weights ?? Weights(MicroQ3),
            settings ?? Settings(),
            out HybridMemoryEstimate? estimate,
            out HybridMemoryProblem problem));
        Assert.IsNull(estimate);
        Assert.AreEqual(expected, problem);
    }
}
