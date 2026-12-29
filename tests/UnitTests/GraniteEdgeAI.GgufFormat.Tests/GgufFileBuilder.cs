using System.Text;

namespace GraniteEdgeAI.GgufFormat.Tests;

/// <summary>
/// Writes small GGUF headers in memory. Values are written exactly as given, so
/// a test can also create a file that breaks the rules.
/// </summary>
internal sealed class GgufFileBuilder
{
    private readonly List<(byte[] Key, byte[] Entry)> _metadata = [];
    private readonly List<byte[]> _tensors = [];

    internal uint Magic { get; set; } = 0x46554747;

    internal uint Version { get; set; } = 3;

    internal ulong? TensorCount { get; set; }

    internal ulong? MetadataCount { get; set; }

    /// <summary>A small but complete Granite hybrid model with two attention layers.</summary>
    internal static GgufFileBuilder CreateHybrid() => new GgufFileBuilder()
        .Text("general.architecture", "granitehybrid")
        .Number("granitehybrid.block_count", 4)
        .Number("granitehybrid.embedding_length", 512)
        .Number("granitehybrid.attention.head_count", 8)
        .Numbers("granitehybrid.attention.head_count_kv", 0, 2, 0, 2)
        .Number("granitehybrid.ssm.state_size", 128)
        .Number("granitehybrid.ssm.conv_kernel", 4)
        .Number("granitehybrid.ssm.inner_size", 1024)
        .Number("granitehybrid.ssm.group_count", 1)
        .Texts("tokenizer.ggml.tokens", "a", "b", "c")
        .Tensor("token_embd.weight", GgufTensorType.Q4_K, 0, 512, 3)
        .Tensor("output_norm.weight", GgufTensorType.F32, 864, 10)
        .Tensor("blk.0.ffn_down.weight", GgufTensorType.Q4_K, 928, 512, 8);

    internal GgufFileBuilder Entry(string key, uint type, Action<BinaryWriter> writeValue) =>
        Entry(Encoding.UTF8.GetBytes(key), type, writeValue);

    internal GgufFileBuilder Entry(byte[] key, uint type, Action<BinaryWriter> writeValue)
    {
        _metadata.Add((key, Write(writer =>
        {
            WriteText(writer, key);
            writer.Write(type);
            writeValue(writer);
        })));
        return this;
    }

    internal GgufFileBuilder Text(string key, string value) =>
        Entry(key, 8, writer => WriteText(writer, Encoding.UTF8.GetBytes(value)));

    internal GgufFileBuilder Number(string key, uint value) =>
        Entry(key, 4, writer => writer.Write(value));

    internal GgufFileBuilder Numbers(string key, params int[] values) =>
        List(key, 5, (ulong)values.Length, writer => Array.ForEach(values, writer.Write));

    internal GgufFileBuilder Texts(string key, params string[] values) =>
        List(key, 8, (ulong)values.Length, writer =>
            Array.ForEach(values, value => WriteText(writer, Encoding.UTF8.GetBytes(value))));

    internal GgufFileBuilder List(string key, uint itemType, ulong count, Action<BinaryWriter> writeItems) =>
        Entry(key, 9, writer =>
        {
            writer.Write(itemType);
            writer.Write(count);
            writeItems(writer);
        });

    internal GgufFileBuilder Tensor(string name, GgufTensorType type, ulong offset, params ulong[] dimensions) =>
        Tensor(name, (uint)type, offset, dimensions);

    internal GgufFileBuilder Tensor(string name, uint type, ulong offset, params ulong[] dimensions)
    {
        _tensors.Add(Write(writer =>
        {
            WriteText(writer, Encoding.UTF8.GetBytes(name));
            writer.Write((uint)dimensions.Length);
            Array.ForEach(dimensions, writer.Write);
            writer.Write(type);
            writer.Write(offset);
        }));
        return this;
    }

    internal GgufFileBuilder Without(string key)
    {
        _metadata.RemoveAll(item => Encoding.UTF8.GetString(item.Key) == key);
        return this;
    }

    internal GgufFileBuilder WithoutTensors()
    {
        _tensors.Clear();
        return this;
    }

    internal byte[] Build() => Write(writer =>
    {
        writer.Write(Magic);
        writer.Write(Version);
        writer.Write(TensorCount ?? (ulong)_tensors.Count);
        writer.Write(MetadataCount ?? (ulong)_metadata.Count);
        _metadata.ForEach(item => writer.Write(item.Entry));
        _tensors.ForEach(writer.Write);
    });

    private static byte[] Write(Action<BinaryWriter> write)
    {
        using MemoryStream stream = new();
        using BinaryWriter writer = new(stream);
        write(writer);
        writer.Flush();
        return stream.ToArray();
    }

    private static void WriteText(BinaryWriter writer, byte[] text)
    {
        writer.Write((ulong)text.Length);
        writer.Write(text);
    }
}
