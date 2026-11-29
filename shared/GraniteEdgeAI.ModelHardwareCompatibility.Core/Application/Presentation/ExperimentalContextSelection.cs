namespace GraniteEdgeAI.ModelHardwareCompatibility.Core.Application.Presentation;

// Zero is uninitialised, -1 is the frozen default, otherwise the chosen profile.
// CAS makes configuration and first use mutually exclusive even under races.
internal sealed class ExperimentalContextSelection
{
    private int state;

    internal void Configure(int contextTokens)
    {
        if (contextTokens is not (2048 or 4096))
            throw new ArgumentOutOfRangeException(nameof(contextTokens));
        if (Interlocked.CompareExchange(ref state, contextTokens, 0) != 0)
            throw new InvalidOperationException("The experiment profile is already configured or in use.");
    }

    internal int FreezeAndGet()
    {
        int observed = Interlocked.CompareExchange(ref state, -1, 0);
        return observed == 0 ? -1 : observed;
    }
}
