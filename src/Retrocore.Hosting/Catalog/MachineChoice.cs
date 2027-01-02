// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Catalog;

/// <summary>
///  A setting of a machine: a launch option and its values.
/// </summary>
/// <param name="Option">The launch option it sets, such as <c>monitor</c>.</param>
/// <param name="Label">What the setting is called.</param>
/// <param name="Values">The values it can take.</param>
/// <param name="Default">The value used when the launch leaves it out, as the debug host defaults it.</param>
internal sealed record MachineChoice(string Option, string Label, IReadOnlyList<ChoiceValue> Values, object Default)
{
    /// <summary>
    ///  Gets whether the setting is only for a machine with a printer.
    /// </summary>
    internal bool NeedsPrinter { get; init; }

    /// <summary>
    ///  Gets the printer that the setting is for, by its value of the <c>printer</c> option, or null for any.
    /// </summary>
    internal string? OnlyPrinter { get; init; }

    /// <summary>
    ///  Gets whether the setting is only for a machine with an RS-232 interface, by its <c>userPort</c> option.
    /// </summary>
    internal bool NeedsRs232 { get; init; }

    /// <summary>
    ///  Gets the display adapter that the setting is for, by its value of the <c>displayAdapter</c> option, or null for any.
    /// </summary>
    internal string? OnlyAdapter { get; init; }
}
