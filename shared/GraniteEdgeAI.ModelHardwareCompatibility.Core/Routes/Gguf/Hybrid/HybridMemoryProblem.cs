namespace GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;

/// <summary>Why there is no estimate. The caller must then say "not sure".</summary>
internal enum HybridMemoryProblem
{
    None = 0,

    /// <summary>The engine or processor was not checked.</summary>
    UncheckedPlatform,

    /// <summary>The model has a size that was not checked, or impossible weights.</summary>
    UncheckedModel,

    /// <summary>A setting is outside the checked range.</summary>
    UncheckedSettings,

    /// <summary>
    /// A request does not fit in the context, or cannot follow the one before it.
    /// </summary>
    ImpossibleChat
}
