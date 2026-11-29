using System;
using System.Collections.Generic;
using System.Threading;
using System.Threading.Tasks;
using GraniteEdgeAI.ModelHardwareCompatibility.Core.Application.Presentation;
using GraniteEdgeAI.Features.ApplicationComposition;
using ExperimentTelemetry = GraniteEdgeAI.Features.Measurement.ExperimentTelemetry;

namespace GraniteEdgeAI.Features.ModelHardwareCompatibility.Infrastructure;

internal delegate bool CompatibilityFreshInputBinder(
    CompatibilityFreshResourcesInput freshResources,
    out CompatibilityProductionInput? input);

internal sealed class CompatibilityEvaluationOrchestrator
{
    private readonly ICompatibilityFreshResourcesSource _freshResourcesSource;
    private readonly TimeProvider _timeProvider;

    private CompatibilityEvaluationOrchestrator(
        ICompatibilityFreshResourcesSource freshResourcesSource,
        TimeProvider timeProvider)
    {
        _freshResourcesSource = freshResourcesSource
            ?? throw new ArgumentNullException(nameof(freshResourcesSource));
        _timeProvider = timeProvider
            ?? throw new ArgumentNullException(nameof(timeProvider));
    }

    internal static CompatibilityEvaluationOrchestrator CreateForAuthority(
        object authorityToken,
        ICompatibilityFreshResourcesSource freshResourcesSource,
        TimeProvider timeProvider)
    {
        A1BackendProductionAuthorities.AssertAuthorityToken(authorityToken);
        return new(freshResourcesSource, timeProvider);
    }

    internal async Task<CompatibilityEvaluation> EvaluateAuthorityAsync(
        IReadOnlySet<string> optedInEvidence,
        Func<CompatibilityFreshResourcesInput, IReadOnlySet<string>,
            DateTimeOffset, CancellationToken, CompatibilityEvaluation> evaluator,
        CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(optedInEvidence);
        ArgumentNullException.ThrowIfNull(evaluator);
        ExperimentTelemetry.Record("fit_assessment_started");
        CompatibilityFreshResourcesInput? fresh =
            await CaptureFreshAsync(cancellationToken);
        if (fresh is null)
        {
            ExperimentTelemetry.Record("fit_assessment_finished", outcome: "FreshResourcesUnavailable");
#if DEBUG
            WriteCompatibilityDiagnostic(
                "Granite.Compatibility branch=authority-fresh-resources-unavailable");
#endif
            return new CompatibilityEvaluation(
                Fallback(cancellationToken), null, null);
        }

        DateTimeOffset evaluatedAtUtc = _timeProvider.GetUtcNow();
        ExperimentTelemetry.Record("fit_resources_captured", availableBytes: fresh.AvailableSystemMemoryBytes);
        CompatibilityEvaluation result = await Task.Run(
            () => evaluator(
                fresh,
                optedInEvidence,
                evaluatedAtUtc,
                cancellationToken),
            cancellationToken);
        ExperimentTelemetry.Record("fit_assessment_finished", outcome: result.Screen.State.ToString());
        return result;
    }

    internal async Task<CompatibilityScreenModel> EvaluateBoundAsync(
        CompatibilityFreshInputBinder binder,
        CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(binder);
        ExperimentTelemetry.Record("fit_assessment_started");
        CompatibilityFreshResourcesInput? fresh =
            await CaptureFreshAsync(cancellationToken);
        if (fresh is null ||
            !binder(fresh, out CompatibilityProductionInput? input))
        {
            ExperimentTelemetry.Record("fit_assessment_finished", outcome: "InputUnavailable");
#if DEBUG
            WriteCompatibilityDiagnostic(
                $"Granite.Compatibility branch=bound-input-refused freshAvailable={fresh is not null}");
#endif
            return Fallback(cancellationToken);
        }

        ExperimentTelemetry.Record("fit_resources_captured", availableBytes: fresh.AvailableSystemMemoryBytes);
        CompatibilityScreenModel result = await Task.Run(
            () => CompatibilityEngine.Run(
                input!,
                _timeProvider,
                cancellationToken),
            cancellationToken);
        ExperimentTelemetry.Record("fit_assessment_finished", outcome: result.State.ToString());
        return result;
    }

    private async Task<CompatibilityFreshResourcesInput?> CaptureFreshAsync(
        CancellationToken cancellationToken)
    {
        try
        {
            return await _freshResourcesSource.CaptureAsync(cancellationToken);
        }
        catch (CompatibilityFreshResourcesUnavailableException exception)
        {
#if DEBUG
            string reason = Enum.IsDefined(exception.Reason)
                ? exception.Reason.ToString()
                : "Unknown";
            WriteCompatibilityDiagnostic(
                $"Granite.Compatibility branch=resource-capture-refused reason={reason}");
#endif
            return null;
        }
    }

    private static CompatibilityScreenModel Fallback(
        CancellationToken cancellationToken) =>
        CompatibilityEngine.RunWithAvailableAdapters(cancellationToken);

#if DEBUG
    private static void WriteCompatibilityDiagnostic(string message)
    {
        try
        {
            System.Diagnostics.Debug.WriteLine(message);
        }
        catch
        {
            // Diagnostics must never alter an operational outcome.
        }
    }
#endif
}
