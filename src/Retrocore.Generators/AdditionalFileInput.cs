// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Microsoft.CodeAnalysis;
using Microsoft.CodeAnalysis.Diagnostics;

namespace Retrocore.Generators;

/// <summary>
///  Value-equatable snapshot of an <see cref="AdditionalText"/> and its optional dialect metadata.
/// </summary>
/// <param name="Path">The file path.</param>
/// <param name="Text">The file text, or null if unreadable.</param>
/// <param name="Dialect">Optional RetrocoreDialect metadata value.</param>
internal readonly record struct AdditionalFileInput(string Path, string? Text, string? Dialect)
{
    /// <summary>
    ///  Reads an additional file's text and optional dialect metadata.
    /// </summary>
    /// <param name="file">The additional file.</param>
    /// <param name="options">Optional analyzer config options for per-file metadata.</param>
    /// <param name="cancellation">Cancellation token.</param>
    /// <returns>A value-equatable snapshot.</returns>
    internal static AdditionalFileInput From(
        AdditionalText file,
        AnalyzerConfigOptionsProvider? options,
        CancellationToken cancellation)
    {
        string? dialect = null;
        if (options is not null
            && options.GetOptions(file).TryGetValue("build_metadata.AdditionalFiles.RetrocoreDialect", out string? text)
            && !string.IsNullOrWhiteSpace(text))
        {
            dialect = text;
        }

        return new(file.Path, file.GetText(cancellation)?.ToString(), dialect);
    }
}