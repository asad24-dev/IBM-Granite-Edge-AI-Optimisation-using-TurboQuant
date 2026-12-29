namespace GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;

/// <summary>How one block of weights is stored. Unlisted types are not checked.</summary>
internal enum HybridWeightType
{
    Unspecified = 0,
    F32,
    F16,
    Q4_0,
    Q4_1,
    Q8_0,
    Q2_K,
    Q3_K,
    Q4_K,
    Q5_K,
    Q6_K
}
