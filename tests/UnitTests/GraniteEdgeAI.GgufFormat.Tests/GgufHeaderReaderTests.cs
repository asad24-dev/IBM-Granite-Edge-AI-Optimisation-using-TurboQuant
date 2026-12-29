namespace GraniteEdgeAI.GgufFormat.Tests;

[TestClass]
public sealed class GgufHeaderReaderTests
{
    [TestMethod]
    public void TryRead_CompleteHeader_ReturnsWeightsAndSizes()
    {
        byte[] file = GgufFileBuilder.CreateHybrid().Build();

        GgufHeader header = ReadValid(file);

        Assert.AreEqual(3U, header.Version);
        Assert.HasCount(3, header.Tensors);
        GgufTensor last = header.Tensors[2];
        Assert.AreEqual("blk.0.ffn_down.weight", last.Name);
        Assert.AreEqual(GgufTensorType.Q4_K, last.Type);
        CollectionAssert.AreEqual(new ulong[] { 512, 8 }, last.Dimensions.ToArray());
        Assert.AreEqual(2_304UL, last.ByteLength); // 16 blocks of 144 bytes
        Assert.AreEqual(928UL, last.Offset);
        Assert.AreEqual(864UL + 40 + 2_304, header.WeightBytes);

        ulong paddedHeader = ((ulong)file.Length + 31) / 32 * 32;
        Assert.AreEqual(paddedHeader + 928 + 2_304, header.RequiredFileLength);
    }

    [TestMethod]
    public void TryRead_Metadata_KeepsOnlyWhatDescribesTheModel()
    {
        GgufHeader header = ReadValid(new GgufFileBuilder()
            .Text("short", "text")
            .Text("long", new string('x', 257))
            .Number("number", 7)
            .Entry("negative", 5, writer => writer.Write(-1))
            .Entry("decimal", 6, writer => writer.Write(1.5f))
            .Numbers("numbers", 1, 0, 3)
            .Numbers("negatives", 1, -1)
            .List("large", 4, 2_000, writer => writer.Write(new byte[8_000]))
            .Texts("texts", "a", "b")
            .Build());

        Assert.IsTrue(header.Metadata.TryGetText("short", out string? text));
        Assert.AreEqual("text", text);
        Assert.IsTrue(header.Metadata.TryGetNumber("number", out ulong number));
        Assert.AreEqual(7UL, number);
        Assert.IsTrue(header.Metadata.TryGetNumbers("numbers", out IReadOnlyList<ulong>? numbers));
        CollectionAssert.AreEqual(new ulong[] { 1, 0, 3 }, numbers.ToArray());
        Assert.IsTrue(header.Metadata.TryGetListLength("large", out ulong largeLength));
        Assert.AreEqual(2_000UL, largeLength);
        Assert.IsTrue(header.Metadata.TryGetListLength("texts", out ulong textCount));
        Assert.AreEqual(2UL, textCount);

        Assert.IsTrue(header.Metadata.Contains("long"));
        Assert.IsFalse(header.Metadata.TryGetText("long", out _));
        Assert.IsTrue(header.Metadata.Contains("negative"));
        Assert.IsFalse(header.Metadata.TryGetNumber("negative", out _));
        Assert.IsTrue(header.Metadata.Contains("decimal"));
        Assert.IsFalse(header.Metadata.TryGetNumber("decimal", out _));
        Assert.IsFalse(header.Metadata.TryGetNumbers("negatives", out _));
        Assert.IsFalse(header.Metadata.TryGetNumbers("large", out _));
        Assert.IsFalse(header.Metadata.Contains("missing"));
    }

    [TestMethod]
    [DataRow(0U, 1, 255UL)]
    [DataRow(2U, 2, 65_535UL)]
    [DataRow(4U, 4, 4_294_967_295UL)]
    [DataRow(10U, 8, 18_446_744_073_709_551_615UL)]
    public void TryRead_LargestUnsignedNumber_IsKept(uint type, int size, ulong expected)
    {
        byte[] value = [.. Enumerable.Repeat((byte)0xFF, size)];
        GgufHeader header = ReadValid(new GgufFileBuilder()
            .Entry("number", type, writer => writer.Write(value)).Build());

        Assert.IsTrue(header.Metadata.TryGetNumber("number", out ulong number));
        Assert.AreEqual(expected, number);
    }

    [TestMethod]
    [DataRow(1U, 1, 127UL)]
    [DataRow(3U, 2, 32_767UL)]
    [DataRow(5U, 4, 2_147_483_647UL)]
    [DataRow(11U, 8, 9_223_372_036_854_775_807UL)]
    public void TryRead_SignedNumber_IsKeptUnlessNegative(uint type, int size, ulong largest)
    {
        byte[] negative = [.. Enumerable.Repeat((byte)0xFF, size)];
        byte[] positive = [.. negative];
        positive[^1] = 0x7F;
        GgufHeader header = ReadValid(new GgufFileBuilder()
            .Entry("negative", type, writer => writer.Write(negative))
            .Entry("positive", type, writer => writer.Write(positive))
            .Build());

        Assert.IsFalse(header.Metadata.TryGetNumber("negative", out _));
        Assert.IsTrue(header.Metadata.TryGetNumber("positive", out ulong number));
        Assert.AreEqual(largest, number);
    }

    [TestMethod]
    [DataRow(GgufTensorType.F32, 1_024UL)]
    [DataRow(GgufTensorType.F16, 512UL)]
    [DataRow(GgufTensorType.Q4_0, 144UL)]
    [DataRow(GgufTensorType.Q4_1, 160UL)]
    [DataRow(GgufTensorType.Q8_0, 272UL)]
    [DataRow(GgufTensorType.Q2_K, 84UL)]
    [DataRow(GgufTensorType.Q3_K, 110UL)]
    [DataRow(GgufTensorType.Q4_K, 144UL)]
    [DataRow(GgufTensorType.Q5_K, 176UL)]
    [DataRow(GgufTensorType.Q6_K, 210UL)]
    public void TryRead_EachWeightType_HasTheRightSize(GgufTensorType type, ulong bytesFor256Weights)
    {
        GgufHeader header = ReadValid(new GgufFileBuilder().Tensor("w", type, 0, 256, 3).Build());

        Assert.AreEqual(type, header.Tensors[0].Type);
        Assert.AreEqual(bytesFor256Weights * 3, header.Tensors[0].ByteLength);
    }

    [TestMethod]
    public void TryRead_VersionTwoAndCustomAlignment_AreAccepted()
    {
        byte[] file = new GgufFileBuilder { Version = 2 }
            .Number("general.alignment", 64)
            .Tensor("first", GgufTensorType.F32, 0, 1)
            .Tensor("second", GgufTensorType.F32, 64, 1)
            .Build();

        GgufHeader header = ReadValid(file);

        Assert.AreEqual(8UL, header.WeightBytes);
        ulong paddedHeader = ((ulong)file.Length + 63) / 64 * 64;
        Assert.AreEqual(paddedHeader + 64 + 4, header.RequiredFileLength);
    }

    [TestMethod]
    public void TryRead_NoWeights_NeedsNoPadding()
    {
        byte[] file = new GgufFileBuilder().Number("number", 1).Build();

        Assert.AreEqual((ulong)file.Length, ReadValid(file).RequiredFileLength);
    }

    [TestMethod]
    public void TryRead_LongestNamesAndText_AreAccepted()
    {
        string key = new('k', 65_535);
        string name = new('n', 63);
        string text = new('t', 256);

        GgufHeader header = ReadValid(new GgufFileBuilder()
            .Text(key, text).Tensor(name, GgufTensorType.F32, 0, 1).Build());

        Assert.AreEqual(name, header.Tensors[0].Name);
        Assert.IsTrue(header.Metadata.TryGetText(key, out string? kept));
        Assert.AreEqual(text, kept);
    }

    [TestMethod]
    public void TryRead_ValuesAcrossTheBufferEdge_AreReadCorrectly()
    {
        // The reader fills a buffer of 64 KiB at a time.
        for (int length = 65_300; length <= 65_536; length++)
        {
            byte[] file = new GgufFileBuilder()
                .List("bytes", 0, (ulong)length, writer => writer.Write(new byte[length]))
                .Number("general.alignment", 64)
                .Number("number", 0x01020304)
                .Tensor("weight", GgufTensorType.F32, 0, 5)
                .Build();

            GgufHeader header = ReadValid(file);

            Assert.IsTrue(header.Metadata.TryGetNumber("number", out ulong number));
            Assert.AreEqual(0x01020304UL, number);
            Assert.AreEqual("weight", header.Tensors[0].Name);
            Assert.AreEqual((((ulong)file.Length + 63) / 64 * 64) + 20, header.RequiredFileLength);
        }
    }

    [TestMethod]
    public void TryRead_HeaderAtTheSizeLimit_IsTheLargestAccepted()
    {
        const int limit = (int)GgufHeaderReader.MaximumHeaderBytes;
        int listStart = new GgufFileBuilder().List("bytes", 0, 0, _ => { }).Build().Length;

        Assert.IsNotNull(ReadValid(CreateFile(limit)));
        AssertProblem(GgufHeaderProblem.LimitExceeded, CreateFile(limit + 1));

        byte[] CreateFile(int size)
        {
            byte[] file = new GgufFileBuilder().List("bytes", 0, (ulong)(size - listStart), _ => { }).Build();
            Array.Resize(ref file, size);
            return file;
        }
    }

    [TestMethod]
    [DataRow(2U, 2)]
    [DataRow(6U, 4)]
    [DataRow(7U, 1)]
    [DataRow(12U, 8)]
    public void TryRead_LongList_IsSkippedToTheNextValue(uint itemType, int itemSize)
    {
        GgufMetadata metadata = ReadValid(new GgufFileBuilder()
            .List("list", itemType, 1_025, writer => writer.Write(new byte[1_025 * itemSize]))
            .Number("number", 7)
            .Build()).Metadata;

        Assert.IsFalse(metadata.TryGetNumbers("list", out _));
        Assert.IsTrue(metadata.TryGetNumber("number", out ulong number));
        Assert.AreEqual(7UL, number);
    }

    [TestMethod]
    public void TryRead_ManyShortLists_KeepsALimitedAmount()
    {
        GgufFileBuilder builder = new();
        for (int index = 0; index < 100; index++)
        {
            builder.List($"list.{index}", 0, 1_024, writer => writer.Write(new byte[1_024]));
        }

        GgufMetadata metadata = ReadValid(builder.Build()).Metadata;

        Assert.AreEqual(64, Enumerable.Range(0, 100).Count(index => metadata.TryGetNumbers($"list.{index}", out _)));
        Assert.IsTrue(metadata.TryGetListLength("list.99", out ulong length));
        Assert.AreEqual(1_024UL, length);
    }

    [TestMethod]
    public void TryRead_WrongFileOrVersion_IsRefused()
    {
        AssertProblem(GgufHeaderProblem.NotGguf, new GgufFileBuilder { Magic = 0x4C4D4747 });
        AssertProblem(GgufHeaderProblem.UnsupportedVersion, new GgufFileBuilder { Version = 1 });
        AssertProblem(GgufHeaderProblem.UnsupportedVersion, new GgufFileBuilder { Version = 4 });
        AssertProblem(GgufHeaderProblem.UnsupportedVersion, new GgufFileBuilder { Version = 0x0300_0000 });
    }

    [TestMethod]
    public void TryRead_ClaimsThatAreTooLarge_AreRefusedWithoutReservingMemory()
    {
        GgufFileBuilder[] files =
        [
            new() { TensorCount = ulong.MaxValue },
            new() { MetadataCount = GgufHeaderReader.MaximumItems + 1 },
            new GgufFileBuilder().Entry("text", 8, writer => writer.Write(ulong.MaxValue)),
            new GgufFileBuilder().List("numbers", 10, ulong.MaxValue, _ => { }),
            new GgufFileBuilder().List("wraps to zero", 10, 1UL << 61, _ => { }),
            new GgufFileBuilder().List("numbers", 10, GgufHeaderReader.MaximumHeaderBytes, _ => { }),
            new GgufFileBuilder().List("texts", 8, 1, writer => writer.Write(ulong.MaxValue)),
            new GgufFileBuilder().Tensor(new string('n', 64), GgufTensorType.F32, 0, 1),
            new GgufFileBuilder().Number(new string('k', 65_536), 1),
        ];
        byte[][] contents = [.. files.Select(file => file.Build())];

        long before = GC.GetAllocatedBytesForCurrentThread();
        foreach (byte[] content in contents)
        {
            AssertProblem(GgufHeaderProblem.LimitExceeded, content);
        }

        Assert.IsLessThan(4L * 1024 * 1024, GC.GetAllocatedBytesForCurrentThread() - before);
    }

    [TestMethod]
    public void TryRead_InvalidMetadata_IsRefused()
    {
        GgufFileBuilder[] files =
        [
            new GgufFileBuilder().Number("same", 1).Number("same", 2),
            new GgufFileBuilder().Number(string.Empty, 1),
            new GgufFileBuilder().Number("cut\0off", 1),
            new GgufFileBuilder().Entry("type", 13, _ => { }),
            new GgufFileBuilder().List("nested", 9, 1, _ => { }),
            new GgufFileBuilder().Entry([0xFF], 4, writer => writer.Write(1)),
            new GgufFileBuilder().Entry("text", 8, writer => writer.Write([1, 0, 0, 0, 0, 0, 0, 0, 0xFF])),
            new GgufFileBuilder().Number("general.alignment", 0),
            new GgufFileBuilder().Number("general.alignment", 48),
            new GgufFileBuilder().Text("general.alignment", "32"),
            new GgufFileBuilder().Entry("general.alignment", 10, writer => writer.Write(32UL)),
        ];

        foreach (GgufFileBuilder file in files)
        {
            AssertProblem(GgufHeaderProblem.InvalidMetadata, file);
        }
    }

    [TestMethod]
    public void TryRead_InvalidWeights_AreRefused()
    {
        ulong largest = 1UL << 58; // times four bytes is the largest accepted size
        GgufFileBuilder[] files =
        [
            new GgufFileBuilder().Tensor("none", GgufTensorType.F32, 0),
            new GgufFileBuilder().Tensor("cut\0off", GgufTensorType.F32, 0, 1),
            new GgufFileBuilder().Tensor("many", GgufTensorType.F32, 0, 1, 1, 1, 1, 1),
            new GgufFileBuilder().Tensor("empty", GgufTensorType.F32, 0, 0),
            new GgufFileBuilder().Tensor("empty", GgufTensorType.F32, 0, 1, 0),
            new GgufFileBuilder().Tensor("part", GgufTensorType.Q4_K, 0, 384),
            new GgufFileBuilder().Tensor("huge", GgufTensorType.F32, 0, ulong.MaxValue),
            new GgufFileBuilder().Tensor("huge", GgufTensorType.F32, 0, largest, 2),
            new GgufFileBuilder().Tensor("huge", GgufTensorType.F32, 0, 1UL << 32, 1UL << 32, 1UL << 32, 1UL << 32),
            new GgufFileBuilder()
                .Tensor("a", GgufTensorType.F32, 0, largest)
                .Tensor("b", GgufTensorType.F32, largest * 4, largest),
            new GgufFileBuilder()
                .Tensor("small", GgufTensorType.F32, 0, 1)
                .Tensor("wraps around", GgufTensorType.F32, 32, (1UL << 62) - 1),
            new GgufFileBuilder().Tensor("gap", GgufTensorType.F32, 32, 1),
            new GgufFileBuilder()
                .Tensor("a", GgufTensorType.F32, 0, 1)
                .Tensor("b", GgufTensorType.F32, 4, 1),
            new GgufFileBuilder()
                .Tensor("same", GgufTensorType.F32, 0, 1)
                .Tensor("same", GgufTensorType.F32, 32, 1),
        ];

        foreach (GgufFileBuilder file in files)
        {
            AssertProblem(GgufHeaderProblem.InvalidTensor, file);
        }
    }

    [TestMethod]
    [DataRow(4U)]
    [DataRow(30U)]
    [DataRow(uint.MaxValue)]
    public void TryRead_UncheckedWeightType_IsRefused(uint type) =>
        AssertProblem(
            GgufHeaderProblem.UnsupportedTensorType,
            new GgufFileBuilder().Tensor("w", type, 0, 256));

    [TestMethod]
    public void TryRead_FileCutAnywhere_IsTruncated()
    {
        byte[] file = GgufFileBuilder.CreateHybrid().Build();

        for (int length = 0; length < file.Length; length++)
        {
            AssertProblem(GgufHeaderProblem.Truncated, file[..length]);
        }
    }

    [TestMethod]
    public void TryRead_AnyDamagedByte_NeverThrows()
    {
        byte[] file = GgufFileBuilder.CreateHybrid().Build();
        for (int index = 0; index < file.Length; index++)
        {
            byte original = file[index];
            for (int value = 0; value <= byte.MaxValue; value++)
            {
                file[index] = (byte)value;
                ReadWithoutThrowing(file);
            }

            file[index] = original;
        }
    }

    [TestMethod]
    public void TryRead_RandomDamage_NeverThrows()
    {
        byte[] file = GgufFileBuilder.CreateHybrid().Build();
        Random random = new(20261229);
        for (int attempt = 0; attempt < 50_000; attempt++)
        {
            byte[] damaged = [.. file];
            for (int change = random.Next(1, 12); change > 0; change--)
            {
                damaged[random.Next(damaged.Length)] = (byte)random.Next(256);
            }

            ReadWithoutThrowing(damaged);
        }
    }

    [TestMethod]
    public void TryRead_StreamThatReturnsOneByteAtATime_GivesTheSameResult()
    {
        byte[] file = GgufFileBuilder.CreateHybrid().Build();
        using SlowStream stream = new(file);

        Assert.IsTrue(GgufHeaderReader.TryRead(stream, out GgufHeader? header, out _));
        CollectionAssert.AreEqual(
            ReadValid(file).Tensors.Select(tensor => tensor.Name).ToArray(),
            header.Tensors.Select(tensor => tensor.Name).ToArray());
        Assert.IsTrue(stream.CanRead, "The caller owns the stream.");
    }

    [TestMethod]
    public void TryRead_NullStream_Throws() =>
        Assert.ThrowsExactly<ArgumentNullException>(
            () => GgufHeaderReader.TryRead(null!, out _, out _));

    [TestMethod]
    public void TryRead_Cancelled_Throws()
    {
        using MemoryStream stream = new(GgufFileBuilder.CreateHybrid().Build());

        Assert.ThrowsExactly<OperationCanceledException>(
            () => GgufHeaderReader.TryRead(stream, out _, out _, new CancellationToken(canceled: true)));
    }

    internal static GgufHeader ReadValid(byte[] file)
    {
        using MemoryStream stream = new(file);
        bool read = GgufHeaderReader.TryRead(stream, out GgufHeader? header, out GgufHeaderProblem problem);
        Assert.AreEqual(GgufHeaderProblem.None, problem);
        Assert.IsTrue(read);
        return header!;
    }

    private static void ReadWithoutThrowing(byte[] file)
    {
        using MemoryStream stream = new(file);
        bool read = GgufHeaderReader.TryRead(stream, out GgufHeader? header, out GgufHeaderProblem problem);
        Assert.AreEqual(read, header is not null);
        Assert.AreEqual(read, problem == GgufHeaderProblem.None);
        if (header is not null)
        {
            GraniteHybridShape.TryCreate(header, out _);
        }
    }

    private static void AssertProblem(GgufHeaderProblem expected, GgufFileBuilder file) =>
        AssertProblem(expected, file.Build());

    private static void AssertProblem(GgufHeaderProblem expected, byte[] file)
    {
        using MemoryStream stream = new(file);
        Assert.IsFalse(GgufHeaderReader.TryRead(stream, out GgufHeader? header, out GgufHeaderProblem problem));
        Assert.IsNull(header);
        Assert.AreEqual(expected, problem);
    }

    private sealed class SlowStream(byte[] content) : MemoryStream(content)
    {
        public override int Read(byte[] buffer, int offset, int count) =>
            base.Read(buffer, offset, Math.Min(count, 1));
    }
}
