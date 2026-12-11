// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Assembler;

/// <summary>
///  An immutable assembly-source/model error, or a warning under a lint rule, with an optional real source location.
/// </summary>
public sealed class AssemblyDiagnostic
{
    /// <summary>
    ///  Creates an actionable diagnostic.
    /// </summary>
    /// <param name="message">The error.</param>
    /// <param name="location">A real source location, or null for a programmatic node.</param>
    /// <param name="statementIndex">The affected model node, or -1 for a project-wide error.</param>
    internal AssemblyDiagnostic(string message, AssemblyLocation? location, int statementIndex = -1)
    {
        Message = message;
        Location = location;
        StatementIndex = statementIndex;
    }

    /// <summary>
    ///  Creates a warning under a lint rule, which an <c>ignore=</c> exclusion can turn off.
    /// </summary>
    /// <param name="message">The warning.</param>
    /// <param name="location">A real source location, or null for a programmatic node.</param>
    /// <param name="rule">The rule's ID, one of <c>DocumentationRules.AssemblerRules</c>.</param>
    internal AssemblyDiagnostic(string message, AssemblyLocation? location, string rule)
        : this(message, location)
    {
        Severity = AssemblyDiagnosticSeverity.Warning;
        Rule = rule;
        Code = rule;
    }

    /// <summary>
    ///  Creates a note about a successful assembly.
    /// </summary>
    /// <param name="message">The note.</param>
    /// <param name="location">A real source location, or null for a programmatic node.</param>
    /// <param name="statementIndex">The model node it is about.</param>
    /// <param name="severity">Its severity, <see cref="AssemblyDiagnosticSeverity.Information"/>.</param>
    internal AssemblyDiagnostic(string message, AssemblyLocation? location, int statementIndex, AssemblyDiagnosticSeverity severity)
        : this(message, location, statementIndex) => Severity = severity;

    /// <summary>
    ///  Gets how serious the diagnostic is: an error fails the assembly, a warning does not.
    /// </summary>
    public AssemblyDiagnosticSeverity Severity { get; } = AssemblyDiagnosticSeverity.Error;

    /// <summary>
    ///  Gets the ID of the lint rule a warning is under, as <c>indirect-page-wrap</c>, or null for an error.
    /// </summary>
    public string? Rule { get; }

    /// <summary>
    ///  Gets a stable diagnostic family: <c>RETROCOREASM001</c> for an error or a note, and a warning's rule.
    /// </summary>
    public string Code { get; } = "RETROCOREASM001";

    /// <summary>
    ///  Gets the actionable error.
    /// </summary>
    public string Message { get; }

    /// <summary>
    ///  Gets the original location, when present.
    /// </summary>
    public AssemblyLocation? Location { get; }

    /// <summary>
    ///  Gets the offending model index, when identifiable.
    /// </summary>
    public int StatementIndex { get; }
}
