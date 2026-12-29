using System.Diagnostics.CodeAnalysis;

namespace GraniteEdgeAI.GgufFormat;

/// <summary>
/// The metadata values that can describe a model's shape: whole numbers, short
/// text, short lists of whole numbers and the length of every list. Other values,
/// such as the word list itself, are skipped to keep memory use small.
/// </summary>
public sealed class GgufMetadata
{
    // Granite files keep about 40 numbers. Without a total, a crafted file could
    // fill hundreds of megabytes with short lists.
    private const int MostKeptNumbers = 64 * 1024;

    private readonly HashSet<string> _keys = new(StringComparer.Ordinal);
    private readonly Dictionary<string, ulong> _numbers = new(StringComparer.Ordinal);
    private readonly Dictionary<string, string> _texts = new(StringComparer.Ordinal);
    private readonly Dictionary<string, ulong> _listLengths = new(StringComparer.Ordinal);
    private readonly Dictionary<string, IReadOnlyList<ulong>> _numberLists = new(StringComparer.Ordinal);

    private int _keptNumbers;

    internal GgufMetadata()
    {
    }

    /// <summary>True when the file has this key, even if its value was skipped.</summary>
    public bool Contains(string key) => _keys.Contains(key);

    /// <summary>Gets a whole number. Negative numbers count as missing.</summary>
    public bool TryGetNumber(string key, out ulong value) => _numbers.TryGetValue(key, out value);

    public bool TryGetText(string key, [NotNullWhen(true)] out string? value) =>
        _texts.TryGetValue(key, out value);

    public bool TryGetListLength(string key, out ulong length) =>
        _listLengths.TryGetValue(key, out length);

    public bool TryGetNumbers(string key, [NotNullWhen(true)] out IReadOnlyList<ulong>? values) =>
        _numberLists.TryGetValue(key, out values);

    /// <summary>Records a key. Returns false when the file repeats it.</summary>
    internal bool TryAddKey(string key) => _keys.Add(key);

    /// <summary>Returns false when a list would go past the total that is kept.</summary>
    internal bool TryReserveNumbers(int count)
    {
        if (count > MostKeptNumbers - _keptNumbers)
        {
            return false;
        }

        _keptNumbers += count;
        return true;
    }

    internal void SetNumber(string key, ulong value) => _numbers.Add(key, value);

    internal void SetText(string key, string value) => _texts.Add(key, value);

    internal void SetListLength(string key, ulong length) => _listLengths.Add(key, length);

    internal void SetNumbers(string key, IReadOnlyList<ulong> values) => _numberLists.Add(key, values);
}
