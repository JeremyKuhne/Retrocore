// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Microsoft.CodeAnalysis.Diagnostics;
using System.Diagnostics.CodeAnalysis;

namespace Retrocore.Tests;

/// <summary>
///  Names the class generated for the ISA description fixture.
/// </summary>
internal sealed class IsaGeneratorOptions : AnalyzerConfigOptions
{
    /// <inheritdoc/>
    public override bool TryGetValue(string key, [NotNullWhen(returnValue: true)] out string? value)
    {
        value = key == "build_metadata.AdditionalFiles.RetrocoreIsaClass" ? "TestIsa" : null;
        return value is not null;
    }
}
