// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Debug.Project;

/// <summary>
///  An environment a template's family builds for.
/// </summary>
/// <param name="Name">The environment, such as <c>dos33</c>.</param>
/// <param name="Suffix">
///  What a target's name ends in after its machine's, such as <c>dos</c> in <c>apple2-dos</c>.
/// </param>
/// <param name="Machine">
///  The catalog id of the machine the family's name means in this environment, such as <c>trs80-model4</c> for the
///  TRS-80's <c>cpm</c>: the family's own unless the template gives another.
/// </param>
/// <param name="Machines">
///  The catalog ids of the family's machines the environment builds for, in the catalog's order.
/// </param>
internal sealed record TemplateEnvironment(string Name, string Suffix, string Machine, IReadOnlyList<string> Machines)
{
    /// <summary>
    ///  Gets the <c>options</c> its targets give, such as the TI-99/4A's <c>memoryExpansion</c>, or null for none.
    /// </summary>
    internal JsonObject? Options { get; init; }

    /// <summary>
    ///  Gets the name of a target of the environment on a machine: <c>&lt;family&gt;-&lt;suffix&gt;</c> for the
    ///  machine the family's name means here, and <c>&lt;catalog id&gt;-&lt;suffix&gt;</c> for another.
    /// </summary>
    /// <param name="family">The family.</param>
    /// <param name="machine">The machine's catalog id.</param>
    /// <returns>The target's name.</returns>
    internal string Target(string family, string machine) => machine == Machine ? $"{family}-{Suffix}" : $"{machine}-{Suffix}";
}
