// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Pc;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The host's hand on a serial mouse, for the <c>ibmpc/mouse</c> and <c>tandy1000/mouse</c> requests.
/// </summary>
/// <remarks>
///  <para>
///   A request moves the mouse by <c>dx</c> dots right and <c>dy</c> lines down of the picture, and with <c>pressed</c>
///   sets its left button, or with <c>button</c> 2 its right. Microsoft's driver moves its pointer a dot of 640 for each
///   step across, and a line for every two down, while the mouse is slow. In a mode of 200 lines each is two of
///   the picture's, so there a step is one of the picture's dots or lines, and the target gives the ratio of its other
///   modes. A fast move goes twice as far in the driver, which the host doesn't undo.
///  </para>
/// </remarks>
/// <param name="mouse">The mouse.</param>
internal sealed class PcMouse(PcSerialMouse mouse)
{
    private int _across;
    private int _down;
    private bool _left;
    private bool _right;

    /// <summary>
    ///  Does what a request asks. What is left of a step waits for the next one.
    /// </summary>
    /// <param name="args">The request's arguments.</param>
    /// <param name="across">The steps that some of the picture's dots make.</param>
    /// <param name="down">The steps that some of its lines make.</param>
    /// <returns>The empty answer.</returns>
    /// <exception cref="ArgumentException">There is no such button.</exception>
    internal JsonObject Request(JsonObject args, (int Steps, int Dots) across, (int Steps, int Lines) down)
    {
        _across += (args.Int("dx") ?? 0) * across.Steps;
        _down += (args.Int("dy") ?? 0) * down.Steps;
        mouse.Move(_across / across.Dots, _down / down.Lines);
        _across %= across.Dots;
        _down %= down.Lines;
        if (args.Bool("pressed") is { } pressed)
        {
            switch (args.Int("button") ?? 0)
            {
                case 0:
                    _left = pressed;
                    break;
                case 2:
                    _right = pressed;
                    break;
                default:
                    throw new ArgumentException("button must be 0, the left, or 2, the right.");
            }

            mouse.SetButtons(_left, _right);
        }

        return [];
    }
}
