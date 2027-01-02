// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  The speed of the 400K drives' motors, which the computer sets with the low byte of each line's sound word.
/// </summary>
/// <remarks>
///  <para>
///   A PAL (ASG) makes a pulse each line from the byte's low six bits, in steps of eight of the 68000's clocks, 44 a
///   line: they go into a shift register, whose first bit is the exclusive or of its first and last, and the pulse ends
///   once it has come to 30 [1]. The ROM works out its bytes by the same register run backward from <c>$0B</c>, which
///   takes three steps to 30, 40 of them at most: with the step that ends the pulse, 4 to 44 steps. So the pulse leaves
///   from 40 steps of the line to none, and the ROM's speeds go up with what it leaves.
///  </para>
///  <para>
///   The drive takes the part of the time its /PWM line is low, and its speed goes up in a line with it: at 9.4% it turns
///   at between 305 and 380 revolutions a minute, and at 91%, which 40 of the 44 steps are, at between 625 and 780
///   [2, 2.17]. The middles are used here. The ROM times the tachometer at two settings and works out the others from
///   them, so it takes any drive. It spreads a setting between two steps over ten lines, which the motor evens out: it
///   comes within 1% of a new speed in at most 150 ms from one zone's to the next [2, 2.3.3]. Here it goes 1/1,024 of
///   the way each line, which takes about 100 ms. It follows /PWM with the motor off too, so a motor that starts is at
///   its speed at once, where the drive may take 400 ms.
///  </para>
///  <para>
///   References: [1] the equations of the board's PALs, decoded from the fuse maps of a 1983 prototype (the plans
///   repository's <c>docs/macintosh/pals</c>), and schematic 050-0073-C (Apple); [2] <em>Specification for 3.5 Inch Single Sided Disk Drive</em>,
///   699-0285-A (Apple, December 1984).
///  </para>
/// </remarks>
internal sealed class MacDiskSpeed
{
    /// <summary>
    ///  The steps in a line.
    /// </summary>
    internal const int StepsPerLine = MacVideo.ClocksPerLine / 8;

    private const int RegisterMask = 0x3F;
    private const int PulseEnd = 30;

    // The speeds at 9.4% and 91%.
    private const double LowSpeed = (305 + 380) / 2.0;
    private const double HighSpeed = (625 + 780) / 2.0;
    private const double SpeedPerPart = (HighSpeed - LowSpeed) / (0.91 - 0.094);
    private const int LinesAveraged = 1024;

    private static readonly byte[] s_stepsLeft = CreateSteps();

    /// <summary>
    ///  Gets the speed, in revolutions a minute.
    /// </summary>
    public double Speed { get; private set; } = SpeedFor(low: 0);

    /// <summary>
    ///  Gets the steps of a line the pulse for a byte leaves.
    /// </summary>
    /// <param name="value">The byte.</param>
    /// <returns>The steps, 0-43 of the line's 44.</returns>
    internal static int StepsLeft(byte value) => s_stepsLeft[value & RegisterMask];

    /// <summary>
    ///  Adds a line.
    /// </summary>
    /// <param name="value">The low byte of its sound word.</param>
    internal void AddLine(byte value) =>
        Speed += (SpeedFor(StepsLeft(value) / (double)StepsPerLine) - Speed) / LinesAveraged;

    /// <summary>
    ///  Goes at once to the speed that a frame's lines come to.
    /// </summary>
    /// <param name="sound">The sound words, each with a byte in its low half.</param>
    internal void Settle(ReadOnlySpan<byte> sound)
    {
        int steps = 0;
        for (int i = 1; i < sound.Length; i += 2) { steps += StepsLeft(sound[i]); }
        Speed = SpeedFor(steps / (double)(sound.Length / 2 * StepsPerLine));
    }

    /// <summary>
    ///  Gets the speed the motor settles at.
    /// </summary>
    /// <param name="low">The part of the time that /PWM is low, 0-1.</param>
    /// <returns>The speed, in revolutions a minute.</returns>
    internal static double SpeedFor(double low) => LowSpeed + ((low - 0.094) * SpeedPerPart);

    private static byte[] CreateSteps()
    {
        byte[] steps = new byte[RegisterMask + 1];
        for (int value = 0; value < steps.Length; value++)
        {
            // From 0 the register stays there, and the pulse fills the line.
            int register = value;
            int pulse = 1;
            while (register != PulseEnd && pulse < StepsPerLine)
            {
                register = ((register << 1) & RegisterMask) | ((register ^ (register >> 5)) & 1);
                pulse++;
            }

            steps[value] = (byte)(StepsPerLine - pulse);
        }

        return steps;
    }
}
