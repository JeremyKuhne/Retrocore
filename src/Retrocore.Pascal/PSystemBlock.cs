// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Pascal;

/// <summary>
///  A program, unit, procedure or function whose declarations or code a listing of the p-System's version IV.0 is in.
/// </summary>
internal sealed class PSystemBlock
{
    /// <summary>
    ///  Constructs a program or unit.
    /// </summary>
    /// <param name="heading">Its heading.</param>
    /// <param name="unit">How many programs and units came before it.</param>
    internal PSystemBlock(string heading, int unit)
    {
        Heading = heading;
        Unit = unit;
        IsOuter = true;
    }

    /// <summary>
    ///  Constructs a procedure or function.
    /// </summary>
    /// <param name="heading">Its heading.</param>
    /// <param name="unit">Its program's or unit's <see cref="Unit"/>.</param>
    /// <param name="forward">
    ///  The headings the block around it has declared before, which have the parameters and result a later one leaves out.
    /// </param>
    internal PSystemBlock(string heading, int unit, Dictionary<string, string> forward)
    {
        Unit = unit;
        Heading = forward.Remove(PascalListing.HeadingName(heading), out string? first)
            ? first
            : heading;

        IsSegment = Heading.StartsWith("SEGMENT", StringComparison.OrdinalIgnoreCase);
    }

    /// <summary>
    ///  Gets its heading, with its parameters.
    /// </summary>
    internal string Heading { get; }

    /// <summary>
    ///  Gets how many programs and units came before its own.
    /// </summary>
    internal int Unit { get; }

    /// <summary>
    ///  Gets whether it is a program or unit.
    /// </summary>
    internal bool IsOuter { get; }

    /// <summary>
    ///  Gets whether it is a segment procedure.
    /// </summary>
    internal bool IsSegment { get; }

    /// <summary>
    ///  Gets or sets whether the listing is in the unit's <c>INTERFACE</c>, whose headings have their code later.
    /// </summary>
    internal bool InInterface { get; set; }

    /// <summary>
    ///  Gets or sets its segment and procedure, once a line shows them.
    /// </summary>
    internal (int Segment, int Procedure)? Number { get; set; }

    /// <summary>
    ///  Gets the headings declared in it whose code comes later, by name.
    /// </summary>
    internal Dictionary<string, string> Forward { get; } = [with(StringComparer.OrdinalIgnoreCase)];

    /// <summary>
    ///  Gets where its variables have got to.
    /// </summary>
    internal PSystemWords Words { get; } = new();
}
