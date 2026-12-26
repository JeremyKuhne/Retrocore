// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The 1351 mouse of a launched 64 or 128, which the display's pointer moves through <c>retro/mouse1351</c>. The request
///  is there only with the mouse.
/// </summary>
internal static class Mouse1351
{
    /// <summary>
    ///  Its name, as the Machine view gives it.
    /// </summary>
    internal const string Name = "1351 mouse";

    /// <summary>
    ///  The request that moves the mouse and presses its buttons.
    /// </summary>
    internal const string RequestName = "retro/mouse1351";

    private const string Description = "The launch's controllerType option: joystick, koalaPad, mouse1351, or "
        + "mouse1351Joystick for programs that know no mouse. The host's mouse moves it, and the left and right buttons are "
        + "its own.";

    /// <summary>
    ///  Reads a 64's or 128's <c>controllerType</c>.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>What is in control port 1; a joystick when it is left out.</returns>
    /// <exception cref="ArgumentException">There is no such controller.</exception>
    internal static CommodoreController Launched(JsonObject args) => (args.String("controllerType") ?? "joystick") switch
    {
        "joystick" => CommodoreController.Joystick,
        KoalaPad.TypeName => CommodoreController.KoalaPad,
        "mouse1351" => CommodoreController.Mouse,
        "mouse1351Joystick" => CommodoreController.MouseAsJoystick,
        _ => throw new ArgumentException("controllerType must be joystick, koalaPad, mouse1351 or mouse1351Joystick.")
    };

    /// <summary>
    ///  Makes the mouse a launch asks for, and answers its request.
    /// </summary>
    /// <param name="controller">The controller, one of the mouse's modes.</param>
    /// <param name="cyclesPerSecond">The SID's clock.</param>
    /// <param name="requests">The machine's requests, which the mouse's joins.</param>
    /// <returns>The mouse, for the machine's bus.</returns>
    internal static Commodore1351Mouse Connect(
        CommodoreController controller,
        double cyclesPerSecond,
        Dictionary<string, Func<JsonObject, JsonObject>> requests)
    {
        Commodore1351Mouse mouse = new(controller == CommodoreController.MouseAsJoystick, cyclesPerSecond);
        requests[RequestName] = args => Request(mouse, args);
        return mouse;
    }

    /// <summary>
    ///  Gets the Machine view's row for a machine with the mouse in a port of its own.
    /// </summary>
    /// <param name="mouse">The mouse, or null when it has none.</param>
    /// <returns>The row, or none without the mouse.</returns>
    internal static IEnumerable<HardwareRow> Row(Commodore1351Mouse? mouse) => mouse is null
        ? []
        : [new("mouse1351", "Control port 1", Text(mouse), Description)];

    /// <summary>
    ///  Gets the mouse's name and mode.
    /// </summary>
    /// <param name="mouse">The mouse.</param>
    /// <returns>The text.</returns>
    internal static string Text(Commodore1351Mouse mouse) => mouse.IsJoystick ? Name + " as a joystick" : Name;

    // retro/mouse1351: moves the mouse by dx dots right and dy down of the picture, a count for each, and with pressed sets
    // its left button, or with button 2 its right.
    private static JsonObject Request(Commodore1351Mouse mouse, JsonObject args)
    {
        if (args.Bool("pressed") is { } pressed)
        {
            switch (args.Int("button") ?? 0)
            {
                case 0:
                    mouse.Left = pressed;
                    break;
                case 2:
                    mouse.Right = pressed;
                    break;
                default:
                    throw new ArgumentException("button must be 0, the left, or 2, the right.");
            }
        }

        mouse.Move(args.Int("dx") ?? 0, args.Int("dy") ?? 0);
        return [];
    }
}
