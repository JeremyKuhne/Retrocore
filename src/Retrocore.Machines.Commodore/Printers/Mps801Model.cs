// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Commodore.Printers;

/// <summary>
///  What tells Commodore's MPS-803 from its MPS-801 (<see cref="Mps801Printer"/>).
/// </summary>
public sealed class Mps801Model
{
    /// <summary>
    ///  How wide a dot is, with the ink's spread. The MPS-803's wires are 0.3 mm (<i>Printer User's Guide</i>,
    ///  appendix A). The other two printers' manuals don't say, and are taken to be the same.
    /// </summary>
    internal const double DotMillimeters = 0.3 + PrinterFont.InkSpreadMillimeters;

    // A dot is a circle, on grids with 720 columns to the inch and as many rows, or 1,008.
    private static readonly ushort[] s_circle =
        [0x3E00, 0x7F00, 0xFF80, 0xFF80, 0xFF80, 0xFF80, 0xFF80, 0x7F00, 0x3E00];
    private static readonly ushort[] s_tallCircle =
    [
        0x3E00, 0x7F00, 0x7F00, 0xFF80, 0xFF80, 0xFF80, 0xFF80, 0xFF80, 0xFF80, 0xFF80, 0x7F00, 0x7F00, 0x3E00
    ];

    private Mps801Model(string name, CommodoreCharacters characters, string source, PaperFormat paper)
    {
        Name = name;
        Characters = characters;
        Paper = paper;
        Font = characters.ToFont(name, source, Mps801Printer.DotsPerInch, paper.RowsPerInch / paper.PinRows);
    }

    /// <summary>
    ///  Gets the MPS-801.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   One hammer strikes the seven dots of a column, 1/9 inch from the top of one line of pictures to the next, so
    ///   that they are 1/63 inch apart. It prints 50 characters a second from the left to the right only. The
    ///   carriage takes 160 ms to start and 160 ms to come back, and the paper 200 ms for a line of text and 133 ms
    ///   for one of a picture (<i>MPS-801 Service Manual</i>, PN-314003-04, 1985).
    ///  </para>
    /// </remarks>
    public static Mps801Model Mps801 { get; } = new(
        "MPS-801",
        Mps801Font.Characters,
        "Dot charts of the MPS-801 Dot Matrix Printer User's Manual, appendix C.",
        Format(rowsPerInch: 1008, stepsPerInch: 144, pinRows: 16, s_tallCircle))
    {
        TextSteps = 24,
        PictureSteps = 16,
        TextStepsPerSecond = 120,
        PictureStepsPerSecond = 120,
        DotTime = 1_000_000 / 300,
        CarriageTime = 320_000
    };

    /// <summary>
    ///  Gets the MPS-803.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Its pins are 1/72 inch apart, and it prints 60 characters a second in both directions. The paper moves four
    ///   lines of text a second and 5.6 of a picture (<i>MPS-803 Printer User's Guide</i>, appendix A). Lines of a
    ///   picture are seven pins apart, 72/7 to the inch, as that appendix has it, and touch each other. Section 10 of
    ///   the same guide's chapter 2 has them 9 to the inch, as on the MPS-801, which would leave gaps between them.
    ///  </para>
    /// </remarks>
    public static Mps801Model Mps803 { get; } = new(
        "MPS-803",
        Mps803Font.Characters,
        "Dot charts of the MPS-803 Printer User's Guide (1984), appendix B.",
        Format(rowsPerInch: 720, stepsPerInch: 72, pinRows: 10, s_circle))
    {
        TextSteps = 12,
        PictureSteps = 7,
        TextStepsPerSecond = 48,
        PictureStepsPerSecond = 39,
        DotTime = 1_000_000 / 360,
        CarriageTime = 0
    };

    /// <summary>
    ///  Gets what the printer is called.
    /// </summary>
    public string Name { get; }

    /// <summary>
    ///  Gets the printer's characters as a font.
    /// </summary>
    public PrinterFont Font { get; }

    /// <summary>
    ///  Gets its characters.
    /// </summary>
    internal CommodoreCharacters Characters { get; }

    /// <summary>
    ///  Gets its paper.
    /// </summary>
    internal PaperFormat Paper { get; }

    /// <summary>
    ///  Gets how far a line of text is from the next, in the paper's steps.
    /// </summary>
    internal int TextSteps { get; private init; }

    /// <summary>
    ///  Gets how far a line of a picture is from the next, in the paper's steps.
    /// </summary>
    internal int PictureSteps { get; private init; }

    /// <summary>
    ///  Gets how fast the paper moves by a line of text.
    /// </summary>
    internal int TextStepsPerSecond { get; private init; }

    /// <summary>
    ///  Gets how fast the paper moves by a line of a picture.
    /// </summary>
    internal int PictureStepsPerSecond { get; private init; }

    /// <summary>
    ///  Gets how long the head takes from one dot to the next, in microseconds.
    /// </summary>
    internal int DotTime { get; private init; }

    /// <summary>
    ///  Gets how long the carriage takes to start and to come back, in microseconds.
    /// </summary>
    internal int CarriageTime { get; private init; }

    /// <summary>
    ///  Gets the sheets of a printer, 8.5 inches by 11.
    /// </summary>
    /// <param name="rowsPerInch">The grid's rows to the inch.</param>
    /// <param name="stepsPerInch">The paper's steps to the inch.</param>
    /// <param name="pinRows">How many rows below a pin the next one is.</param>
    /// <param name="dot">A dot's shape.</param>
    /// <returns>What the sheets are.</returns>
    internal static PaperFormat Format(int rowsPerInch, int stepsPerInch, int pinRows, ushort[] dot) => new()
    {
        WidthPoints = 612,
        HeightPoints = 792,
        ColumnsPerInch = CommodorePrinter.GridColumns,
        RowsPerInch = rowsPerInch,
        StepsPerInch = stepsPerInch,
        LeftEdge = CommodorePrinter.GridColumns / 4,
        PinRows = pinRows,
        Dot = dot
    };

    /// <summary>
    ///  Gets the sheets of a printer whose pins are 1/72 inch apart.
    /// </summary>
    /// <param name="stepsPerInch">The paper's steps to the inch.</param>
    /// <returns>What the sheets are.</returns>
    internal static PaperFormat Format(int stepsPerInch) => Format(rowsPerInch: 720, stepsPerInch, pinRows: 10, s_circle);
}
