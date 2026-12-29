using System.Diagnostics.CodeAnalysis;
using System.Numerics;

namespace GraniteEdgeAI.GgufFormat;

/// <summary>
/// Reads the metadata and the list of weights at the start of a GGUF file. The
/// weights themselves are not read, so this takes a few megabytes even for a
/// large model.
///
/// The file is not trusted. Damage gives a <see cref="GgufHeaderProblem"/>. The
/// rules for the layout of the weights follow the pinned engine.
/// </summary>
public static class GgufHeaderReader
{
    /// <summary>Granite headers take about 3.6 MB. This bounds the work for any file.</summary>
    public const int MaximumHeaderBytes = 64 * 1024 * 1024;

    /// <summary>Limit for metadata entries and for weight blocks. Granite files have a few hundred.</summary>
    public const int MaximumItems = 100_000;

    private const uint Magic = 0x46554747; // "GGUF" as a little-endian number
    private const uint OldestVersion = 2;
    private const uint NewestVersion = 3;
    private const int MaximumKeyBytes = 65_535;
    private const int MaximumTensorNameBytes = 63; // the engine's limit
    private const int MaximumDimensions = 4;
    private const int LongestKeptText = 256;
    private const int LongestKeptList = 1_024;
    private const string AlignmentKey = "general.alignment";
    private const uint DefaultAlignment = 32;

    // Far above any real file, and small enough that adding two sizes cannot overflow.
    private const ulong LargestSize = 1UL << 60;

    private enum ValueType : uint
    {
        UInt8 = 0,
        Int8 = 1,
        UInt16 = 2,
        Int16 = 3,
        UInt32 = 4,
        Int32 = 5,
        Float32 = 6,
        Boolean = 7,
        Text = 8,
        List = 9,
        UInt64 = 10,
        Int64 = 11,
        Float64 = 12,
    }

    /// <summary>
    /// Reads from the current position of <paramref name="stream"/>, which must be
    /// the start of the file. The stream stays open and is left at an unspecified
    /// position. Reading is synchronous, so call this away from a UI thread.
    /// Errors of the stream itself, such as a removed disk, are not caught.
    /// </summary>
    /// <returns>True when the header is complete and valid.</returns>
    /// <exception cref="OperationCanceledException">
    /// Cancellation was requested. It is checked between reads.
    /// </exception>
    public static bool TryRead(
        Stream stream,
        [NotNullWhen(true)] out GgufHeader? header,
        out GgufHeaderProblem problem,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(stream);

        try
        {
            header = Read(new GgufByteReader(stream, MaximumHeaderBytes, cancellationToken));
            problem = GgufHeaderProblem.None;
            return true;
        }
        catch (GgufFormatException exception)
        {
            header = null;
            problem = exception.Problem;
            return false;
        }
    }

    private static GgufHeader Read(GgufByteReader reader)
    {
        Require(reader.ReadUInt32() == Magic, GgufHeaderProblem.NotGguf);
        uint version = reader.ReadUInt32();
        Require(version is >= OldestVersion and <= NewestVersion, GgufHeaderProblem.UnsupportedVersion);

        ulong tensorCount = reader.ReadUInt64();
        ulong metadataCount = reader.ReadUInt64();
        Require(
            tensorCount <= MaximumItems && metadataCount <= MaximumItems,
            GgufHeaderProblem.LimitExceeded);

        GgufMetadata metadata = ReadMetadata(reader, metadataCount);
        ulong alignment = GetAlignment(metadata);
        List<GgufTensor> tensors = ReadTensors(reader, tensorCount, alignment, out ulong dataLength);

        ulong weightBytes = 0;
        foreach (GgufTensor tensor in tensors)
        {
            weightBytes += tensor.ByteLength;
        }

        return new GgufHeader(
            version,
            metadata,
            tensors.AsReadOnly(),
            weightBytes,
            tensors.Count == 0 ? reader.Position : AlignUp(reader.Position, alignment) + dataLength);
    }

    private static GgufMetadata ReadMetadata(GgufByteReader reader, ulong count)
    {
        GgufMetadata metadata = new();
        for (ulong index = 0; index < count; index++)
        {
            string key = reader.ReadText(MaximumKeyBytes, GgufHeaderProblem.InvalidMetadata);
            Require(
                key.Length > 0 && !HasNull(key) && metadata.TryAddKey(key),
                GgufHeaderProblem.InvalidMetadata);

            ValueType type = (ValueType)reader.ReadUInt32();
            Require(key != AlignmentKey || type == ValueType.UInt32, GgufHeaderProblem.InvalidMetadata);
            ReadValue(reader, metadata, key, type);
        }

        return metadata;
    }

    private static void ReadValue(GgufByteReader reader, GgufMetadata metadata, string key, ValueType type)
    {
        if (type == ValueType.Text)
        {
            ulong length = reader.ReadUInt64();
            if (length <= LongestKeptText)
            {
                metadata.SetText(key, reader.DecodeText((int)length, GgufHeaderProblem.InvalidMetadata));
            }
            else
            {
                reader.Skip(length);
            }
        }
        else if (type == ValueType.List)
        {
            ReadList(reader, metadata, key);
        }
        else if (IsWholeNumber(type))
        {
            if (ReadNumber(reader, type) is { } number)
            {
                metadata.SetNumber(key, number);
            }
        }
        else
        {
            reader.Skip(GetSize(type));
        }
    }

    private static void ReadList(GgufByteReader reader, GgufMetadata metadata, string key)
    {
        ValueType type = (ValueType)reader.ReadUInt32();
        ulong count = reader.ReadUInt64();
        // Every item takes at least one byte, so a larger count cannot fit.
        Require(count <= MaximumHeaderBytes, GgufHeaderProblem.LimitExceeded);

        if (type == ValueType.Text)
        {
            for (ulong index = 0; index < count; index++)
            {
                reader.Skip(reader.ReadUInt64());
            }
        }
        else if (IsWholeNumber(type) && count <= LongestKeptList && metadata.TryReserveNumbers((int)count))
        {
            ulong?[] numbers = new ulong?[count];
            for (int index = 0; index < numbers.Length; index++)
            {
                numbers[index] = ReadNumber(reader, type);
            }

            if (Array.TrueForAll(numbers, number => number.HasValue))
            {
                metadata.SetNumbers(key, Array.AsReadOnly(Array.ConvertAll(numbers, number => number!.Value)));
            }
        }
        else
        {
            reader.Skip(count * GetSize(type));
        }

        metadata.SetListLength(key, count);
    }

    /// <summary>Reads a whole number, or null when it is negative.</summary>
    private static ulong? ReadNumber(GgufByteReader reader, ValueType type)
    {
        long signed;
        switch (type)
        {
            case ValueType.UInt8:
                return reader.ReadByte();
            case ValueType.UInt16:
                return reader.ReadUInt16();
            case ValueType.UInt32:
                return reader.ReadUInt32();
            case ValueType.UInt64:
                return reader.ReadUInt64();
            case ValueType.Int8:
                signed = unchecked((sbyte)reader.ReadByte());
                break;
            case ValueType.Int16:
                signed = unchecked((short)reader.ReadUInt16());
                break;
            case ValueType.Int32:
                signed = unchecked((int)reader.ReadUInt32());
                break;
            default:
                signed = unchecked((long)reader.ReadUInt64());
                break;
        }

        return signed < 0 ? null : (ulong)signed;
    }

    private static bool IsWholeNumber(ValueType type) => type
        is ValueType.UInt8 or ValueType.Int8
        or ValueType.UInt16 or ValueType.Int16
        or ValueType.UInt32 or ValueType.Int32
        or ValueType.UInt64 or ValueType.Int64;

    /// <summary>Lists inside lists end up here too. The engine does not accept them.</summary>
    private static ulong GetSize(ValueType type) => type switch
    {
        ValueType.UInt8 or ValueType.Int8 or ValueType.Boolean => 1,
        ValueType.UInt16 or ValueType.Int16 => 2,
        ValueType.UInt32 or ValueType.Int32 or ValueType.Float32 => 4,
        ValueType.UInt64 or ValueType.Int64 or ValueType.Float64 => 8,
        _ => throw new GgufFormatException(GgufHeaderProblem.InvalidMetadata),
    };

    private static ulong GetAlignment(GgufMetadata metadata)
    {
        if (!metadata.Contains(AlignmentKey))
        {
            return DefaultAlignment;
        }

        Require(
            metadata.TryGetNumber(AlignmentKey, out ulong alignment) && BitOperations.IsPow2(alignment),
            GgufHeaderProblem.InvalidMetadata);
        return alignment;
    }

    private static List<GgufTensor> ReadTensors(
        GgufByteReader reader,
        ulong count,
        ulong alignment,
        out ulong dataLength)
    {
        List<GgufTensor> tensors = [];
        HashSet<string> names = new(StringComparer.Ordinal);
        dataLength = 0;
        for (ulong index = 0; index < count; index++)
        {
            GgufTensor tensor = ReadTensor(reader);

            // The engine also requires every block to follow the previous one.
            Require(
                !HasNull(tensor.Name) && names.Add(tensor.Name) && tensor.Offset == AlignUp(dataLength, alignment),
                GgufHeaderProblem.InvalidTensor);
            dataLength = tensor.Offset + tensor.ByteLength;
            Require(dataLength <= LargestSize, GgufHeaderProblem.InvalidTensor);
            tensors.Add(tensor);
        }

        return tensors;
    }

    private static GgufTensor ReadTensor(GgufByteReader reader)
    {
        string name = reader.ReadText(MaximumTensorNameBytes, GgufHeaderProblem.InvalidTensor);
        uint rank = reader.ReadUInt32();
        Require(rank is >= 1 and <= MaximumDimensions, GgufHeaderProblem.InvalidTensor);

        ulong[] dimensions = new ulong[rank];
        for (int index = 0; index < dimensions.Length; index++)
        {
            dimensions[index] = reader.ReadUInt64();
        }

        uint typeId = reader.ReadUInt32();
        Require(
            GgufTensorTypes.TryGetBlock(typeId, out ulong blockWeights, out ulong blockBytes),
            GgufHeaderProblem.UnsupportedTensorType);
        Require(dimensions[0] % blockWeights == 0, GgufHeaderProblem.InvalidTensor);

        UInt128 bytes = (UInt128)(dimensions[0] / blockWeights) * blockBytes;
        Require(IsValidSize(bytes), GgufHeaderProblem.InvalidTensor);
        for (int index = 1; index < dimensions.Length; index++)
        {
            bytes *= dimensions[index];
            Require(IsValidSize(bytes), GgufHeaderProblem.InvalidTensor);
        }

        return new GgufTensor(
            name,
            Array.AsReadOnly(dimensions),
            (GgufTensorType)typeId,
            (ulong)bytes,
            reader.ReadUInt64());

        static bool IsValidSize(UInt128 size) => size > 0 && size <= LargestSize;
    }

    /// <summary>The engine would stop reading the name there and could mix up two names.</summary>
    private static bool HasNull(string name) => name.Contains('\0');

    private static ulong AlignUp(ulong value, ulong alignment) =>
        (value + alignment - 1) / alignment * alignment;

    private static void Require([DoesNotReturnIf(false)] bool condition, GgufHeaderProblem problem)
    {
        if (!condition)
        {
            throw new GgufFormatException(problem);
        }
    }
}
