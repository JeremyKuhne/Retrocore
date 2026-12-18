// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug.Project;

/// <summary>
///  A machine family a template builds for, with the environments its targets can use.
/// </summary>
/// <param name="Name">The family, as its platform folder names it, such as <c>apple2</c>.</param>
/// <param name="Machine">The catalog id of the machine the family's name means, such as <c>apple2-iiplus</c>.</param>
/// <param name="Environments">
///  The environments its targets can use, in the template's order; the first is the one a machine named alone gets.
/// </param>
internal sealed record TemplateFamily(string Name, string Machine, IReadOnlyList<TemplateEnvironment> Environments)
{
    /// <summary>
    ///  Gets the environment a machine of the family gets when none is named: the first that builds for it.
    /// </summary>
    /// <param name="machine">The machine's catalog id.</param>
    /// <returns>The environment, or null when none of the family's builds for the machine.</returns>
    internal TemplateEnvironment? EnvironmentFor(string machine) => Environments.FirstOrDefault(environment => environment.Machines.Contains(machine));
}
