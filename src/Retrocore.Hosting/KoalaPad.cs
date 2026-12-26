// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Koala Technologies' KoalaPad touch tablet of 1983, which Radio Shack sold for the Color Computer as the TRS-80
///  Touch Pad: a square that says where a stylus or finger presses it, and two buttons above it. The display's
///  pointer is the stylus, through <c>retro/koalaPad</c>.
/// </summary>
/// <remarks>
///  <para>
///   The pad answers as a pair of paddles, with its origin at the upper left. With nothing touching it both read a
///   value below any place on it, by which programs know the stylus is lifted: under about 10 on the Apple II, and
///   about 6 on the 64, the VIC-20 and the Atari (KoalaPad Touch Tablet Owner's Manual, version two, section 2). For
///   the Atari the KoalaWare Instant Programmer's Guide says less than 4, which its target gives.
///   Koala sold a pad tuned for each computer, so each machine gives its own range.
///  </para>
/// </remarks>
/// <param name="apply">Sets the machine's paddles and buttons from the pad.</param>
/// <param name="lifted">What both axes read with nothing touching the pad.</param>
/// <param name="least">What an axis reads at the pad's left or top edge.</param>
/// <param name="most">What an axis reads at its right or bottom edge.</param>
internal sealed class KoalaPad(
    Action<KoalaPad> apply,
    byte lifted = KoalaPad.Lifted,
    byte least = KoalaPad.Least,
    byte most = byte.MaxValue)
{
    /// <summary>
    ///  Its name, as the Machine view gives it.
    /// </summary>
    internal const string Name = "KoalaPad";

    /// <summary>
    ///  What follows the name of what is in port 1 at the start of the 64's joysticks row, the pad or the 1351 mouse.
    /// </summary>
    internal const string InPort1 = " in port 1; ";

    /// <summary>
    ///  The request that moves the stylus and presses the buttons.
    /// </summary>
    internal const string RequestName = "retro/koalaPad";

    /// <summary>
    ///  The launch's <c>controllerType</c> that connects the pad.
    /// </summary>
    internal const string TypeName = "koalaPad";

    // The owner's manual's "values around 6", and its "values less than about 10" of a lifted stylus, which Koala's
    // Micro Illustrator for the Apple II takes at its word: it ignores the pad when either axis reads under 10.
    private const byte Lifted = 6;
    private const byte Least = 10;

    private readonly byte _lifted = lifted;

    /// <summary>
    ///  Gets what the horizontal axis reads.
    /// </summary>
    internal byte X { get; private set; } = lifted;

    /// <summary>
    ///  Gets what the vertical axis reads.
    /// </summary>
    internal byte Y { get; private set; } = lifted;

    /// <summary>
    ///  Gets whether the left button is down.
    /// </summary>
    internal bool Left { get; private set; }

    /// <summary>
    ///  Gets whether the right button is down.
    /// </summary>
    internal bool Right { get; private set; }

    /// <summary>
    ///  Gets the switches the buttons close in a control port of the Commodores: a pair of paddles' buttons, which
    ///  are the joystick's left and right.
    /// </summary>
    internal CommodoreJoystick Switches =>
        (Left ? CommodoreJoystick.Left : 0) | (Right ? CommodoreJoystick.Right : 0);

    /// <summary>
    ///  Connects the pad to a machine, with its stylus lifted.
    /// </summary>
    internal void Connect() => apply(this);

    /// <summary>
    ///  Reads the <c>controllerType</c> of a launch whose machine takes a joystick or the pad.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>Whether it is the pad; a joystick when it is left out.</returns>
    /// <exception cref="ArgumentException">It is neither.</exception>
    internal static bool IsLaunched(JsonObject args) => (args.String("controllerType") ?? "joystick") switch
    {
        "joystick" => false,
        TypeName => true,
        _ => throw new ArgumentException("controllerType must be joystick or koalaPad.")
    };

    /// <summary>
    ///  Answers <c>retro/koalaPad</c>: touches the pad at <c>x</c> and <c>y</c>, each a fraction from 0 to 1 across
    ///  and down it, or with <c>lifted</c> true lifts the stylus; <c>left</c> and <c>right</c> hold or let go of the
    ///  buttons. What is left out stays as it was. Without the pad, nothing happens.
    /// </summary>
    /// <param name="pad">The machine's pad, or null when it has none.</param>
    /// <param name="args">The request's arguments.</param>
    /// <returns>Whether the pad is there, as <c>koalaPad</c>.</returns>
    internal static JsonObject Request(KoalaPad? pad, JsonObject args)
    {
        pad?.Set(args);
        return new JsonObject { ["koalaPad"] = pad is not null };
    }

    /// <summary>
    ///  Gets the Machine view's row for a machine with the pad in a port of its own.
    /// </summary>
    /// <param name="pad">The machine's pad, or null when it has none.</param>
    /// <param name="port">The port's name.</param>
    /// <param name="name">The pad's name there.</param>
    /// <returns>The row, or none without the pad.</returns>
    internal static IEnumerable<HardwareRow> Row(KoalaPad? pad, string port, string name = Name) => pad is null
        ? []
        : [new("koalaPad", port, name, Description)];

    /// <summary>
    ///  What the pad is, for the Machine view.
    /// </summary>
    internal const string Description = "The launch's controllerType option: joystick or koalaPad. The pointer over the "
        + "display's picture is the pad's stylus, and off the picture it is lifted; the left and right mouse buttons are "
        + "the pad's.";

    private void Set(JsonObject args)
    {
        if (args.Bool("lifted") == true)
        {
            X = Y = _lifted;
        }
        else if (args.Double("x") is { } x && args.Double("y") is { } y)
        {
            X = Reading(x);
            Y = Reading(y);
        }

        Left = args.Bool("left") ?? Left;
        Right = args.Bool("right") ?? Right;
        apply(this);
    }

    private byte Reading(double fraction) => (byte)Math.Round(least + (Math.Clamp(fraction, 0, 1) * (most - least)));
}
