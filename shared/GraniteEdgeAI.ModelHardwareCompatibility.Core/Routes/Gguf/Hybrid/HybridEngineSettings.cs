using GraniteEdgeAI.ModelHardwareCompatibility.Core.Domain;

namespace GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;

/// <summary>
/// The engine and processor that the rules and fitted values were checked on.
/// </summary>
internal enum HybridPlatform
{
    Unspecified = 0,

    /// <summary>
    /// AtomicBot llama.cpp commit 519f0c594a8e on the processor only, with AVX2 and
    /// without AVX-512.
    /// </summary>
    AtomicBot519f0c59Avx2
}

/// <summary>
/// The engine settings that change memory use. The caller must also start the engine
/// as in the measured runs, because these are not checked here: one conversation
/// (slot), a memory-mapped model file, a batch of 128, 8 threads, no prompt cache, no
/// graphics card, no draft model and no LoRA adapter. Four slots, for example, need
/// about 170 MiB more on H-Micro.
/// </summary>
internal sealed record HybridEngineSettings
{
    internal required HybridPlatform Platform { get; init; }

    internal required ContextTokenCount Context { get; init; }

    /// <summary>Tokens that the engine reads in one step (ubatch).</summary>
    internal required int MicroBatch { get; init; }

    internal required GgufKvCacheFormat KvCache { get; init; }

    internal required bool FlashAttention { get; init; }

    /// <summary>Whether the engine may copy weights to a faster layout (repack).</summary>
    internal required bool SecondCopy { get; init; }
}
