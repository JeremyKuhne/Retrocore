// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Microsoft.CodeAnalysis;
using Microsoft.CodeAnalysis.Diagnostics;

namespace Retrocore.Tests;

/// <summary>
///  Supplies the ISA class metadata normally supplied by MSBuild.
/// </summary>
internal sealed class IsaGeneratorOptionsProvider : AnalyzerConfigOptionsProvider
{
    private static readonly AnalyzerConfigOptions s_options = new IsaGeneratorOptions();

    /// <inheritdoc/>
    public override AnalyzerConfigOptions GlobalOptions => s_options;

    /// <inheritdoc/>
    public override AnalyzerConfigOptions GetOptions(SyntaxTree tree) => s_options;

    /// <inheritdoc/>
    public override AnalyzerConfigOptions GetOptions(AdditionalText textFile) => s_options;
}
