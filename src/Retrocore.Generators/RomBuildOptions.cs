// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Microsoft.CodeAnalysis.Diagnostics;
using System.Globalization;

namespace Retrocore.Generators;

/// <summary>
///  Value-equatable snapshot of the MSBuild global properties consumed by <see cref="RomAssemblyGenerator"/>.
/// </summary>
/// <param name="IncludePaths">Raw RetrocoreIncludePaths property value.</param>
/// <param name="SdkPaths">Raw RetrocoreSdkPaths property value.</param>
/// <param name="BuildTime">Raw RetrocoreBuildTime property value.</param>
/// <param name="SourceDateEpoch">Raw SOURCE_DATE_EPOCH property value.</param>
internal readonly record struct RomBuildOptions(
    string? IncludePaths,
    string? SdkPaths,
    string? BuildTime,
    string? SourceDateEpoch)
{
    /// <summary>
    ///  Reads the ROM assembly MSBuild properties from global analyzer options.
    /// </summary>
    /// <param name="options">The global analyzer options.</param>
    /// <returns>A value-equatable options snapshot.</returns>
    internal static RomBuildOptions Read(AnalyzerConfigOptions options) => new(
        Property(options, "RetrocoreIncludePaths"),
        Property(options, "RetrocoreSdkPaths"),
        Property(options, "RetrocoreBuildTime"),
        Property(options, "SOURCE_DATE_EPOCH"));

    /// <summary>
    ///  Splits semicolon-delimited include paths once.
    /// </summary>
    /// <returns>The non-empty include paths.</returns>
    internal string[] SplitIncludePaths() => Split(IncludePaths);

    /// <summary>
    ///  Splits semicolon-delimited SDK paths once.
    /// </summary>
    /// <returns>The non-empty SDK paths.</returns>
    internal string[] SplitSdkPaths() => Split(SdkPaths);

    /// <summary>
    ///  Selects a reproducible build timestamp, so generated ROM bytes never depend on the wall clock.
    /// </summary>
    /// <returns>RetrocoreBuildTime or SOURCE_DATE_EPOCH in Unix seconds, otherwise the Unix epoch.</returns>
    internal DateTimeOffset ResolveBuildTime() =>
        TryUnixSeconds(BuildTime, out DateTimeOffset time) || TryUnixSeconds(SourceDateEpoch, out time)
            ? time
            : DateTimeOffset.FromUnixTimeSeconds(0);

    private static string? Property(AnalyzerConfigOptions options, string name) =>
        options.TryGetValue($"build_property.{name}", out string? value) ? value : null;

    private static string[] Split(string? paths) =>
        paths is not null ? paths.Split([';'], StringSplitOptions.RemoveEmptyEntries) : [];

    private static bool TryUnixSeconds(string? text, out DateTimeOffset time)
    {
        if (text is not null && long.TryParse(text, NumberStyles.Integer, CultureInfo.InvariantCulture, out long seconds))
        {
            time = DateTimeOffset.FromUnixTimeSeconds(seconds);
            return true;
        }

        time = default;
        return false;
    }
}