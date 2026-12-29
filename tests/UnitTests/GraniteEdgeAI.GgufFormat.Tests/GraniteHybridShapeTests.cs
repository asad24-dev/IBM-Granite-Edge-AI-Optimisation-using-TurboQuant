namespace GraniteEdgeAI.GgufFormat.Tests;

[TestClass]
public sealed class GraniteHybridShapeTests
{
    [TestMethod]
    public void TryCreate_HybridModel_ReturnsLayerFacts()
    {
        GgufHeader header = GgufHeaderReaderTests.ReadValid(GgufFileBuilder.CreateHybrid().Build());

        Assert.IsTrue(GraniteHybridShape.TryCreate(header, out GraniteHybridShape? shape));
        Assert.AreEqual(512, shape.EmbeddingLength);
        Assert.AreEqual(8, shape.HeadCount);
        Assert.AreEqual(64, shape.HeadDimension);
        Assert.AreEqual(2, shape.KeyValueHeadCount);
        Assert.AreEqual(2, shape.AttentionLayerCount);
        Assert.AreEqual(2, shape.RecurrentLayerCount);
        Assert.AreEqual(128, shape.StateSize);
        Assert.AreEqual(4, shape.ConvolutionWidth);
        Assert.AreEqual(1024, shape.InnerSize);
        Assert.AreEqual(1, shape.GroupCount);
        Assert.AreEqual(3, shape.VocabularySize);
    }

    [TestMethod]
    [DataRow("general.architecture")]
    [DataRow("granitehybrid.block_count")]
    [DataRow("granitehybrid.embedding_length")]
    [DataRow("granitehybrid.attention.head_count")]
    [DataRow("granitehybrid.attention.head_count_kv")]
    [DataRow("granitehybrid.ssm.state_size")]
    [DataRow("granitehybrid.ssm.conv_kernel")]
    [DataRow("granitehybrid.ssm.inner_size")]
    [DataRow("granitehybrid.ssm.group_count")]
    [DataRow("tokenizer.ggml.tokens")]
    public void TryCreate_MissingValue_IsRefused(string key) =>
        AssertRefused(GgufFileBuilder.CreateHybrid().Without(key));

    [TestMethod]
    [DataRow("granitehybrid.block_count", 5U)]
    [DataRow("granitehybrid.embedding_length", 0U)]
    [DataRow("granitehybrid.embedding_length", 513U)]
    [DataRow("granitehybrid.attention.head_count", 0U)]
    [DataRow("granitehybrid.ssm.state_size", uint.MaxValue)]
    [DataRow("granitehybrid.attention.key_length", 32U)]
    [DataRow("granitehybrid.attention.value_length", 32U)]
    [DataRow("granitehybrid.ssm.inner_size", 2_048U)]
    [DataRow("granitehybrid.expert_count", 64U)]
    [DataRow("split.count", 2U)]
    public void TryCreate_ValueThatDoesNotFit_IsRefused(string key, uint value) =>
        AssertRefused(GgufFileBuilder.CreateHybrid().Without(key).Number(key, value));

    [TestMethod]
    [DataRow("granitehybrid.expert_count", 0U)]
    [DataRow("granitehybrid.attention.key_length", 64U)]
    [DataRow("split.count", 1U)]
    public void TryCreate_HarmlessOptionalValue_IsAccepted(string key, uint value)
    {
        GgufHeader header = GgufHeaderReaderTests.ReadValid(GgufFileBuilder.CreateHybrid().Number(key, value).Build());

        Assert.IsTrue(GraniteHybridShape.TryCreate(header, out _));
    }

    [TestMethod]
    public void TryCreate_WordListOfAnotherSize_IsRefused()
    {
        const string key = "tokenizer.ggml.tokens";
        AssertRefused(GgufFileBuilder.CreateHybrid().Without(key).Texts(key, "a", "b"));
    }

    [TestMethod]
    [DataRow(0, 0, 0, 0)]
    [DataRow(0, 2, 0, 4)]
    [DataRow(0, 3, 0, 3)]
    [DataRow(0, 16, 0, 16)]
    public void TryCreate_UnclearCacheHeads_IsRefused(int first, int second, int third, int fourth)
    {
        const string key = "granitehybrid.attention.head_count_kv";
        AssertRefused(GgufFileBuilder.CreateHybrid().Without(key).Numbers(key, first, second, third, fourth));
    }

    [TestMethod]
    public void TryCreate_OtherModelOrNoWeights_IsRefused()
    {
        const string key = "general.architecture";
        AssertRefused(GgufFileBuilder.CreateHybrid().Without(key).Text(key, "llama"));
        AssertRefused(GgufFileBuilder.CreateHybrid().WithoutTensors());
    }

    private static void AssertRefused(GgufFileBuilder file)
    {
        GgufHeader header = GgufHeaderReaderTests.ReadValid(file.Build());

        Assert.IsFalse(GraniteHybridShape.TryCreate(header, out GraniteHybridShape? shape));
        Assert.IsNull(shape);
    }
}
