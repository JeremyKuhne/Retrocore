// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Assembler;

/// <summary>
///  How serious an <see cref="AssemblyDiagnostic"/> is.
/// </summary>
public enum AssemblyDiagnosticSeverity
{
    /// <summary>
    ///  The source does not assemble.
    /// </summary>
    Error,

    /// <summary>
    ///  The source assembles, but something in it is likely a mistake; a lint rule names it, and an <c>ignore=</c>
    ///  exclusion can turn it off.
    /// </summary>
    Warning,

    /// <summary>
    ///  A note about a successful assembly, such as a <c>.using</c> nothing needs, which an editor shows as
    ///  unnecessary.
    /// </summary>
    Information
}
