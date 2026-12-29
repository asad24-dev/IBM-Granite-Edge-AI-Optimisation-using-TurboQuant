namespace GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;

/// <summary>
/// Follows the engine through a chat, request by request, and keeps track of the memory
/// that it adds. The checkpoint rules are those of update_slots in the engine's server
/// (tools/server/server-context.cpp), for one conversation and a model whose recurrent
/// state cannot be rolled back.
/// </summary>
/// <param name="microBatch">Tokens that the engine calculates at once.</param>
/// <param name="checkpointLimit">Most checkpoints kept at a time. 0 turns them off.</param>
/// <param name="checkpointBytes">Size of one checkpoint.</param>
/// <param name="workBytes">Working space for each new token and each token in the chat.</param>
internal sealed class HybridChatFollower(
    int microBatch,
    int checkpointLimit,
    ulong checkpointBytes,
    ulong workBytes)
{
    /// <summary>Tokens that the engine takes from the input at a time (batch), as in all runs.</summary>
    private const int Batch = 128;

    /// <summary>A new checkpoint must be more than this many tokens after the last one.</summary>
    private const int MinimumStep = 256;

    /// <summary>The engine stops this many tokens before the end (checkpoint_offsets).</summary>
    private const int LastTokens = 4;

    /// <summary>The engine rounds the length of the chat up to a multiple of this.</summary>
    private const int CellStep = 256;

    private readonly List<int> _checkpoints = [];
    private long _held;
    private ulong _work;

    /// <summary>Tokens before each checkpoint that is kept now.</summary>
    internal IReadOnlyList<int> Checkpoints => _checkpoints;

    /// <summary>Tokens that the engine holds now.</summary>
    internal long Held => _held;

    /// <summary>The most memory, in bytes, that the chat has added so far.</summary>
    internal ulong LargestGrowth { get; private set; }

    /// <summary>
    /// Most checkpoints that fit in a context. They are more than 256 tokens apart, with
    /// at least one token before the first and one after the last.
    /// </summary>
    internal static int MostCheckpoints(int context, int limit) =>
        Math.Min(limit, ((context - 2) / (MinimumStep + 1)) + 1);

    internal HybridChatStep Follow(HybridChatRequest request)
    {
        int start = FindStart(request, out int? restored);

        // The engine compares the last token before a checkpoint, not their number.
        List<int> erased = _checkpoints.FindAll(position => position - 1 > start);
        _checkpoints.RemoveAll(erased.Contains);

        List<int> dropped = [];
        List<int> saved = [];
        int from = start;
        while (from < request.Input)
        {
            int to = EndOfBatch(from, request);
            if (IsCheckpoint(from, to, request))
            {
                // The engine makes room first, so it never holds more than the limit.
                if (_checkpoints.Count == checkpointLimit)
                {
                    dropped.Add(_checkpoints[0]);
                    _checkpoints.RemoveAt(0);
                }

                _checkpoints.Add(from);
                saved.Add(from);
            }

            Work(from, to);
            from = to;
        }

        // The answer is made one token at a time, so only the length of the chat counts.
        _held = request.Held;
        Work((int)_held - 1, (int)_held);
        return new HybridChatStep(restored, erased, dropped, saved, request.Input - start);
    }

    /// <summary>Finds the first token to read, and the checkpoint that the engine goes back to.</summary>
    private int FindStart(HybridChatRequest request, out int? restored)
    {
        restored = null;

        // At least one token must be read, also when the whole input is known.
        int known = Math.Min(request.Shared, request.Input - 1);
        if (known == 0 || known == _held)
        {
            return known;
        }

        // The state is already past this point, so go back to the last checkpoint that
        // is not. Without one, start again.
        int index = _checkpoints.FindLastIndex(position => position <= known);
        restored = index < 0 ? null : _checkpoints[index];
        return restored ?? 0;
    }

    /// <summary>
    /// The engine also ends a batch before the last user message. With checkpoints on, it
    /// does so twice more near the end of the input.
    /// </summary>
    private int EndOfBatch(int from, HybridChatRequest request)
    {
        int to = Math.Min(request.Input, from + Batch);
        StopAt(request.BeforeLastMessage);
        if (checkpointLimit > 0)
        {
            StopAt(request.Input - Math.Min(Batch, LastTokens + microBatch));
            StopAt(request.Input - LastTokens);
        }

        return to;

        void StopAt(int position) => to = position > from ? Math.Min(to, position) : to;
    }

    private bool IsCheckpoint(int from, int to, HybridChatRequest request)
    {
        bool atLastMessage = from == request.BeforeLastMessage;
        bool nearEnd = from > request.BeforeLastMessage && request.Input < to + microBatch;
        return checkpointLimit > 0
            && from > 0
            && (atLastMessage || nearEnd)
            && (_checkpoints.Count == 0 || from > _checkpoints[^1] + MinimumStep);
    }

    /// <summary>
    /// With flash attention off, the engine converts the attention scores to two bytes
    /// each in a working space (ggml_graph_plan, for the scores times the values). It
    /// grows when needed and is not expected to shrink.
    /// </summary>
    private void Work(int from, int to)
    {
        while (from < to)
        {
            int next = Math.Min(to, from + microBatch);
            ulong cells = (ulong)((next + CellStep - 1) / CellStep * CellStep);
            _work = Math.Max(_work, workBytes * (ulong)(next - from) * cells);
            from = next;
        }

        LargestGrowth = Math.Max(LargestGrowth, ((ulong)_checkpoints.Count * checkpointBytes) + _work);
    }
}
