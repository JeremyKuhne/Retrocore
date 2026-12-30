// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using System.Globalization;
using Touki;

namespace Retrocore.Hosting;

/// <summary>
///  Allows an off-machine build and its workers to reuse images without debugger metadata.
/// </summary>
internal sealed class SdkRomImageScope : DisposableBase
{
    private static readonly AsyncLocal<bool> s_active = new();

    private static readonly AsyncLocal<SdkRomCache?> s_cache = new();

    private readonly bool _previous = s_active.Value;
    private readonly SdkRomCache? _previousCache = s_cache.Value;

    /// <summary>
    ///  Opens an off-machine build scope.
    /// </summary>
    /// <param name="cache">Where images are kept for later runs of the program, or null for nowhere.</param>
    internal SdkRomImageScope(SdkRomCache? cache = null)
    {
        s_active.Value = true;
        s_cache.Value = cache;
    }

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            s_active.Value = _previous;
            s_cache.Value = _previousCache;
        }
    }

    /// <summary>
    ///  Builds a ROM or reuses its image when the build does not need debugger metadata.
    /// </summary>
    /// <param name="source">The root supplied by the machine's builder.</param>
    /// <param name="options">The assembler settings for this ROM variant.</param>
    /// <param name="assemble">The machine's usual assembly function.</param>
    /// <param name="allowsBanked">Whether the builder allows banked CPUs.</param>
    /// <param name="symbols">Whether the ROM build needs to retain its resolved symbols.</param>
    /// <returns>The assembly result or the requested cached image.</returns>
    internal static AssemblyResult Assemble(
        AssemblySource source,
        AssemblyOptions options,
        Func<AssemblySource, AssemblyOptions, AssemblyResult> assemble,
        bool allowsBanked = false,
        bool symbols = false)
    {
        using RomBuildSpan time = RomBuildTimes.Building();
        if (!s_active.Value
            || options.Dialect != AssemblyDialect.Native
            || source.Dialect is not null
            || options.SourceDialectSelected is not null
            || options.SourceResolver is not (SdkSourceResolver or OverlayBaseResolver)
            || options.IncludePaths.Count != 0
            || options.SdkPaths.Count != 0
            || options.PredefinedTexts.Count != 0
            || options.LinkerConfiguration is not null)
        {
            return RomBuildTimes.Count(assemble(source, options), cached: false);
        }

        SdkRomImageKey key = new(
            source.Path,
            options.Cpu,
            options.Origin,
            options.ImageSize,
            options.WidthPolicy,
            options.TrimDefaultSection,
            allowsBanked,
            (options.SourceResolver as OverlayBaseResolver)?.FallbackDirectory,
            string.Concat(options.PredefinedSymbols
                .Select(pair => string.Create(CultureInfo.InvariantCulture, $"{pair.Key.Length}:{pair.Key}={pair.Value};"))),
            (options.MaximumIncludeDepth, options.MaximumMacroDepth, options.MaximumRepeatCount, options.MaximumExpandedLines));

        SdkRomCache? cache = s_cache.Value;
        AssemblyResult? image = SdkRomImages.Find(key, symbols, source);
        if (image is null && cache?.Find(key, symbols, source) is { } kept)
        {
            SdkRomImages.Save(key, symbols, kept);
            image = kept.Result;
        }

        if (image is not null) { return RomBuildTimes.Count(image, cached: true); }

        SdkRomImageInputs read = new(source, options.SourceResolver);
        AssemblyResult result = assemble(source, options.WithSourceResolver(read, read.SelectDialect));
        if (result.Success && read.ToImage(result, symbols) is { } saved)
        {
            SdkRomImages.Save(key, symbols, saved);
            cache?.Save(key, symbols, saved);
        }

        return RomBuildTimes.Count(result, cached: false);
    }
}
