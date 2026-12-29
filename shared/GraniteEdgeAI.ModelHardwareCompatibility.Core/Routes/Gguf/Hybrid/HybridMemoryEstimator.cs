using System.Diagnostics.CodeAnalysis;
using GraniteEdgeAI.ModelHardwareCompatibility.Core.Domain;

namespace GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;

/// <summary>
/// Version 2 of the engine memory estimate, for Granite 4.0 hybrid models only.
/// The app still decides with version 1, <see cref="GgufResourceEstimator"/>.
///
/// Where the numbers come from:
/// - the engine's source and logs: the cache, state, second copy, output and
///   bookkeeping rules, and the compute rule with flash attention off;
/// - sizes that the engine reports: the compute rule with flash attention on, and the
///   fixed parts in <see cref="HybridCheckedModel"/>;
/// - fitted to measured runs: <see cref="OtherPrivate"/> and <see cref="OtherInRam"/>.
///
/// Anything outside the supported range gives a problem instead of a number. Not every
/// supported combination was measured, see the README. This is a central estimate, not
/// an upper limit.
/// </summary>
internal static class HybridMemoryEstimator
{
    private const ulong Mebibyte = 1024 * 1024;
    private const int SmallestContext = 2_048;
    private const int LargestContext = 8_192;

    // The engine rounds the context up to a multiple of 256.
    private const int ContextStep = 256;

    // Fitted to the H-Micro and H-1B runs from 002 to 027 on the 8 GB laptop.
    private static readonly ByteCount OtherPrivate = Mebibytes(43.4m);

    // Chosen from runs 002-074. Runs 002-084 give 51.9 to 56.8 MiB.
    private static readonly ByteCount OtherInRam = Mebibytes(56m);

    internal static bool TryEstimate(
        HybridModelFacts facts,
        HybridWeights weights,
        HybridEngineSettings settings,
        [NotNullWhen(true)] out HybridMemoryEstimate? estimate,
        out HybridMemoryProblem problem)
    {
        ArgumentNullException.ThrowIfNull(facts);
        ArgumentNullException.ThrowIfNull(weights);
        ArgumentNullException.ThrowIfNull(settings);

        estimate = null;
        if (settings.Platform != HybridPlatform.AtomicBot519f0c59Avx2)
        {
            problem = HybridMemoryProblem.UncheckedPlatform;
            return false;
        }

        if (settings.KvCache != GgufKvCacheFormat.F16
            || settings.MicroBatch is not (64 or 128)
            || settings.Context.Tokens is < SmallestContext or > LargestContext
            || settings.Context.Tokens % ContextStep != 0)
        {
            problem = HybridMemoryProblem.UncheckedSettings;
            return false;
        }

        problem = HybridMemoryProblem.UncheckedModel;
        if (weights.Total == ByteCount.Zero
            || weights.Copied > weights.Total
            || HybridCheckedModel.Find(facts, weights)?.FixedBuffers(settings.FlashAttention, settings.MicroBatch)
                is not { } fixedBuffers)
        {
            return false;
        }

        try
        {
            HybridMemoryEstimate calculated = Calculate(facts, weights, settings, fixedBuffers);

            // Add up the totals here once, so that they cannot overflow later.
            _ = calculated.RamAfterLoading;
            _ = calculated.NeededMemory;
            estimate = calculated;
        }
        catch (OverflowException)
        {
            return false;
        }

        problem = HybridMemoryProblem.None;
        return true;
    }

    private static HybridMemoryEstimate Calculate(
        HybridModelFacts facts,
        HybridWeights weights,
        HybridEngineSettings settings,
        decimal fixedBuffers)
    {
        checked
        {
            ulong context = (ulong)settings.Context.Tokens;
            ulong microBatch = (ulong)settings.MicroBatch;
            ulong heads = (ulong)facts.HeadCount;

            // Keys and values, two bytes each.
            ulong cache = 2 * 2 * context * (ulong)facts.AttentionLayerCount
                * (ulong)facts.KeyValueHeadCount * (ulong)(facts.EmbeddingLength / facts.HeadCount);

            // Each recurrent layer keeps a state and its last inputs, four bytes each.
            ulong state = (ulong)facts.StateSize * (ulong)facts.InnerSize;
            ulong lastInputs = (ulong)(facts.ConvolutionWidth - 1)
                * ((ulong)facts.InnerSize + (2 * (ulong)facts.GroupCount * (ulong)facts.StateSize));
            ulong recurrent = 4 * (ulong)facts.RecurrentLayerCount * (state + lastInputs);

            // Without flash attention the engine keeps a score per head and a mask,
            // four bytes each. With it, only a mask of two bytes.
            ulong perToken = settings.FlashAttention ? 2 : 4 * (heads + 1);
            ByteCount compute = ByteCount.FromBytes(context * microBatch * perToken)
                .Add(Mebibytes(fixedBuffers));

            // ggml_backend_sched_new: 60 records of 336 bytes and 61 entries in each
            // of four integer arrays, for every step that the engine allows for. It
            // allows at least 1,024 steps, but all checked models need more.
            ulong steps = 8 * (ulong)weights.BlockCount;
            ulong bookkeeping = steps * ((60 * 336) + (61 * 4 * 4));

            return new HybridMemoryEstimate
            {
                Weights = weights.Total,
                SecondCopy = settings.SecondCopy ? weights.Copied : ByteCount.Zero,
                AttentionCache = ByteCount.FromBytes(cache),
                RecurrentState = ByteCount.FromBytes(recurrent),
                ComputeBuffer = compute,
                OutputBuffer = ByteCount.FromBytes(4 * (ulong)facts.VocabularySize),
                Bookkeeping = ByteCount.FromBytes(bookkeeping),
                OtherPrivate = OtherPrivate,
                OtherInRam = OtherInRam,
            };
        }
    }

    private static ByteCount Mebibytes(decimal count) =>
        ByteCount.FromBytes(Mebibyte).MultiplyByFraction(count);
}
