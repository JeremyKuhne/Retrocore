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

    private readonly bool _previous = s_active.Value;

    /// <summary>
    ///  Opens an off-machine build scope.
    /// </summary>
    internal SdkRomImageScope() => s_active.Value = true;

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (disposing) { s_active.Value = _previous; }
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
        if (!s_active.Value
            || options.Dialect != AssemblyDialect.Native
            || source.Dialect is not null
            || options.SourceDialectSelected is not null
            || options.SourceResolver is not (FileAssemblySourceResolver or OverlayBaseResolver)
            || options.IncludePaths.Count != 0
            || options.SdkPaths.Count != 0
            || options.PredefinedTexts.Count != 0
            || options.LinkerConfiguration is not null)
        {
            return assemble(source, options);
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

        if (SdkRomImages.Find(key, symbols, source) is { } image) { return image; }

        SdkRomImageInputs read = new(source, options.SourceResolver);
        AssemblyResult result = assemble(source, options.WithSourceResolver(read, read.SelectDialect));
        if (result.Success && read.ToImage(result, symbols) is { } saved)
        {
            SdkRomImages.Save(key, symbols, saved);
        }

        return result;
    }
}
