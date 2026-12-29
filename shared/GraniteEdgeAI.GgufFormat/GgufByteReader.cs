using System.Buffers.Binary;
using System.Text;

namespace GraniteEdgeAI.GgufFormat;

/// <summary>
/// Reads little-endian values through one fixed buffer and refuses to go past a
/// total limit. No length found in the file decides how much memory is reserved.
/// </summary>
internal sealed class GgufByteReader(Stream stream, ulong limit, CancellationToken cancellationToken)
{
    internal const int MaximumTake = 64 * 1024;

    // Invalid text is refused instead of being replaced without notice.
    private static readonly UTF8Encoding StrictUtf8 = new(
        encoderShouldEmitUTF8Identifier: false,
        throwOnInvalidBytes: true);

    private readonly byte[] _buffer = new byte[MaximumTake];
    private int _start;
    private int _end;

    /// <summary>Bytes consumed so far.</summary>
    internal ulong Position { get; private set; }

    internal byte ReadByte() => Take(1)[0];

    internal ushort ReadUInt16() => BinaryPrimitives.ReadUInt16LittleEndian(Take(sizeof(ushort)));

    internal uint ReadUInt32() => BinaryPrimitives.ReadUInt32LittleEndian(Take(sizeof(uint)));

    internal ulong ReadUInt64() => BinaryPrimitives.ReadUInt64LittleEndian(Take(sizeof(ulong)));

    /// <summary>Reads text with a 64-bit length in front of it.</summary>
    internal string ReadText(int maximumBytes, GgufHeaderProblem invalidText)
    {
        ulong length = ReadUInt64();
        if (length > (ulong)maximumBytes)
        {
            throw new GgufFormatException(GgufHeaderProblem.LimitExceeded);
        }

        return DecodeText((int)length, invalidText);
    }

    internal string DecodeText(int length, GgufHeaderProblem invalidText)
    {
        try
        {
            return StrictUtf8.GetString(Take(length));
        }
        catch (DecoderFallbackException)
        {
            throw new GgufFormatException(invalidText);
        }
    }

    internal void Skip(ulong count)
    {
        EnsureWithinLimit(count);
        while (count > 0)
        {
            int part = (int)Math.Min(count, MaximumTake);
            Take(part);
            count -= (ulong)part;
        }
    }

    /// <summary>The returned bytes are only valid until the next read.</summary>
    internal ReadOnlySpan<byte> Take(int count)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThan(count, MaximumTake);
        EnsureWithinLimit((ulong)count);
        if (_end - _start < count)
        {
            Fill(count);
        }

        ReadOnlySpan<byte> bytes = _buffer.AsSpan(_start, count);
        _start += count;
        Position += (ulong)count;
        return bytes;
    }

    private void Fill(int count)
    {
        Buffer.BlockCopy(_buffer, _start, _buffer, 0, _end - _start);
        _end -= _start;
        _start = 0;
        while (_end < count)
        {
            cancellationToken.ThrowIfCancellationRequested();
            int read = stream.Read(_buffer, _end, _buffer.Length - _end);
            if (read == 0)
            {
                throw new GgufFormatException(GgufHeaderProblem.Truncated);
            }

            _end += read;
        }
    }

    private void EnsureWithinLimit(ulong count)
    {
        if (count > limit - Position)
        {
            throw new GgufFormatException(GgufHeaderProblem.LimitExceeded);
        }
    }
}
