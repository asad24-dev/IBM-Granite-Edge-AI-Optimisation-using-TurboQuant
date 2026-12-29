namespace GraniteEdgeAI.GgufFormat;

/// <summary>
/// Why a header could not be read. Callers must treat every value except
/// <see cref="None"/> as "not known", never as a size of zero.
/// </summary>
public enum GgufHeaderProblem
{
    None = 0,
    NotGguf,
    UnsupportedVersion,

    /// <summary>The data ended before the header did.</summary>
    Truncated,

    /// <summary>The header claims more data than <see cref="GgufHeaderReader"/> accepts.</summary>
    LimitExceeded,

    InvalidMetadata,
    InvalidTensor,

    /// <summary>The weights use a type whose size has not been checked here.</summary>
    UnsupportedTensorType,
}
