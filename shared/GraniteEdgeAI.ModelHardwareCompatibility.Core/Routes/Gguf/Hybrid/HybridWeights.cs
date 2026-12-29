using GraniteEdgeAI.ModelHardwareCompatibility.Core.Domain;

namespace GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;

/// <summary>The weights of one model file, added up block by block.</summary>
/// <param name="BlockCount">Number of blocks.</param>
/// <param name="Total">Size of all blocks.</param>
/// <param name="Copied">Size of the blocks that the engine can copy to a faster layout.</param>
internal sealed record HybridWeights(int BlockCount, ByteCount Total, ByteCount Copied)
{
    /// <summary>
    /// Returns null when a block has an unknown type or an impossible size, the total
    /// is too large, or there is not exactly one word table.
    ///
    /// These models also use the word table for the output, so the engine copies it
    /// when its type allows that. No checked file has such a word table, so that also
    /// returns null.
    /// </summary>
    internal static HybridWeights? FromBlocks(IReadOnlyCollection<HybridWeightBlock> blocks)
    {
        ArgumentNullException.ThrowIfNull(blocks);

        ByteCount total = ByteCount.Zero;
        ByteCount copied = ByteCount.Zero;
        int wordTables = 0;
        try
        {
            foreach (HybridWeightBlock block in blocks)
            {
                if (block.Type == HybridWeightType.Unspecified
                    || !Enum.IsDefined(block.Type)
                    || block.DimensionCount is < 1 or > 4
                    || block.RowCount == 0
                    || block.Bytes == 0
                    || (block.IsWordTable && block.HasSecondCopy))
                {
                    return null;
                }

                ByteCount size = ByteCount.FromBytes(block.Bytes);
                total = total.Add(size);
                copied = block.HasSecondCopy ? copied.Add(size) : copied;
                wordTables += block.IsWordTable ? 1 : 0;
            }
        }
        catch (OverflowException)
        {
            return null;
        }

        return wordTables == 1 ? new HybridWeights(blocks.Count, total, copied) : null;
    }
}
