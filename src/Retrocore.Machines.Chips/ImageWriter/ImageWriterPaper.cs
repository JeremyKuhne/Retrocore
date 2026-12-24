// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The ImageWriter's paper: sheets 8.5 inches by 11, joined at their ends, that move past the head and go into a PDF
///  file one by one.
/// </summary>
/// <remarks>
///  <para>
///   The paper starts with its first sheet's top edge half an inch above the head's top wire: the three lines below the
///   perforation that the manual has its pages of 60 lines start at, and where the Macintosh's pages expect it. The 8
///   inches that the head prints on are in the middle of the paper's 8.5. A sheet is torn off, and goes into the
///   file, once it has passed the head and either something is printed on a later one or the printer is idle: until then
///   the paper can still move back to it.
///  </para>
///  <para>
///   The picture has 432 dots to the inch, so that the paper's steps, 1/144 inch, are 3 of them and the wires, 1/72
///   inch apart, are 6. The manual gives no size for the dots; here each is 1/72 inch across, so that they just touch
///   those above and below.
///  </para>
/// </remarks>
internal sealed class ImageWriterPaper
{
    /// <summary>
    ///  The paper's steps to the inch.
    /// </summary>
    internal const int StepsPerInch = 144;

    /// <summary>
    ///  The paper's steps from one sheet to the next.
    /// </summary>
    internal const int SheetSteps = 11 * StepsPerInch;

    /// <summary>
    ///  How many parts the head's 8 inches have, for the places of dots: a whole number for each pitch's.
    /// </summary>
    internal const int LineLength = 576 * 340 * 107;

    /// <summary>
    ///  How many columns of dots the sheet's picture has for the head's 8 inches.
    /// </summary>
    internal const int LineColumns = 8 * DotsPerInch;

    private const int DotsPerInch = 432;
    private const int DotsPerStep = DotsPerInch / StepsPerInch;
    private const int DotSize = DotsPerInch / 72;
    private const int Wires = 9;
    private const int LeftEdge = DotsPerInch / 4;
    private const int Width = DotsPerInch * 17 / 2;
    private const int Height = DotsPerInch * 11;
    private const int Stride = Width / 8;

    private readonly PdfPageOutput _output;
    private readonly Dictionary<int, byte[]> _sheets = [];
    private int _tornOff;

    /// <summary>
    ///  Loads the paper.
    /// </summary>
    /// <param name="device">The device whose file takes the sheets.</param>
    internal ImageWriterPaper(OutputDevice device) => _output = new(device);

    /// <summary>
    ///  Gets how far down the paper the head's top wire is, in the paper's steps from the first sheet's top edge.
    /// </summary>
    internal int Position { get; private set; } = StepsPerInch / 2;

    /// <summary>
    ///  Gets whether a sheet has passed the head and isn't torn off.
    /// </summary>
    internal bool HasFinishedSheet => Position >= (_tornOff + 1) * SheetSteps;

    /// <summary>
    ///  Moves the paper.
    /// </summary>
    /// <param name="steps">How far, up past the head, or down when negative.</param>
    internal void Feed(int steps) => Position += steps;

    /// <summary>
    ///  Gets the picture's column where the left edge of a dot is.
    /// </summary>
    /// <param name="place">The dot's place, below <see cref="LineLength"/>.</param>
    /// <returns>The column, from 0 to <see cref="LineColumns"/>, exclusive.</returns>
    internal static int Column(int place) => (int)((long)place * LineColumns / LineLength);

    /// <summary>
    ///  Strikes the paper with the head's wires.
    /// </summary>
    /// <param name="column">Where the dots' left edge is (see <see cref="Column"/>).</param>
    /// <param name="wires">The wires, bit 0 the top one.</param>
    internal void Strike(int column, int wires)
    {
        for (int wire = 0; wire < Wires; wire++)
        {
            if ((wires >> wire & 1) != 0)
            {
                Mark(LeftEdge + column, ((long)Position * DotsPerStep) + (wire * DotSize));
            }
        }
    }

    /// <summary>
    ///  Tears off the sheets that have passed the head, into the file.
    /// </summary>
    internal void TearOff()
    {
        while (HasFinishedSheet)
        {
            // A sheet that nothing was printed on is blank.
            bool isPrinted = _sheets.Remove(_tornOff++, out byte[]? sheet);
            _output.AddPage(isPrinted && sheet is not null ? sheet : new byte[Stride * Height], Width, Height, 612, 792);
        }
    }

    // A dot, round but for its corners, which are off.
    private void Mark(int left, long top)
    {
        for (int row = 0; row < DotSize; row++)
        {
            long y = top + row;
            int number = (int)Math.DivRem(y, Height, out long line);

            // Above the paper's top edge, or on a sheet that is gone, there is nothing to print on.
            if (y < 0 || number < _tornOff)
            {
                continue;
            }

            if (!_sheets.TryGetValue(number, out byte[]? sheet))
            {
                sheet = new byte[Stride * Height];
                _sheets.Add(number, sheet);
            }

            int inset = row is 0 or DotSize - 1 ? 1 : 0;
            for (int x = left + inset; x < left + DotSize - inset; x++)
            {
                sheet[(line * Stride) + (x >> 3)] |= (byte)(0x80 >> (x & 7));
            }
        }
    }
}
