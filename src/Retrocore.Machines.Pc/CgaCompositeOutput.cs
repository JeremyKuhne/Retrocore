// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The resistors and gates of a composite output, which <see cref="CgaComposite"/> makes its signal with.
/// </summary>
/// <param name="Signal">The resistor of the signal that a color chooses, in ohms.</param>
/// <param name="Blue">The resistor of blue, infinite without one.</param>
/// <param name="Green">The resistor of green, infinite without one.</param>
/// <param name="Red">The resistor of red, infinite without one.</param>
/// <param name="Intensity">The resistor of the intensity.</param>
/// <param name="InverterDelay">How much later magenta's and green's waves are than the others', in seconds.</param>
/// <param name="SelectionDelay">
///  How much later the signal is than red, green, blue and the intensity, in seconds.
/// </param>
/// <param name="ColorDelay">How much later a color chooses its signal than its dot starts, in seconds.</param>
/// <param name="WaveDelay">How much later the waves are than their clock, in seconds.</param>
internal readonly record struct CgaCompositeOutput(
    double Signal,
    double Blue,
    double Green,
    double Red,
    double Intensity,
    double InverterDelay,
    double SelectionDelay,
    double ColorDelay,
    double WaveDelay)
{
    // The adapter's gates: an LS04, an LS86 with an LS151 from its selection, those after an S174, and an S74 with the
    // LS151 from its data.
    private const double Inverter = 9.5e-9;
    private const double Selection = 11e-9 + 22.5e-9;
    private const double Latch = Inverter + 9.75e-9 + Selection;
    private const double Wave = 6e-9 + 18e-9;

    private const double None = double.PositiveInfinity;

    /// <summary>
    ///  Gets the old version's of the color/graphics adapter.
    /// </summary>
    public static CgaCompositeOutput Old { get; } =
        new(2200, None, None, None, 5600, Inverter, Selection, Latch, Wave);

    /// <summary>
    ///  Gets the new version's of the color/graphics adapter.
    /// </summary>
    public static CgaCompositeOutput New { get; } =
        new(750, 3000, 1000, 2000, 680, Inverter, Selection, Latch, Wave);

    /// <summary>
    ///  Gets the PCjr's and the first Tandy 1000's, whose signals all go from the video chip through one buffer.
    /// </summary>
    public static CgaCompositeOutput Pcjr { get; } = new(750, 3300, 1100, 2200, 750, 0, 0, 0, 0);

    /// <summary>
    ///  Gets the Tandy 1000 SX's, whose signals go through one buffer too.
    /// </summary>
    public static CgaCompositeOutput Tandy1000Sx { get; } = new(1200, 3300, 1100, 2200, 750, 0, 0, 0, 0);
}
