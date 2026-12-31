// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.AtariST;

namespace Retrocore.Hosting;

/// <summary>
///  Steers TOS's pointer to the host's. The mouse only moves by steps, so this reads where TOS has its pointer whenever
///  the mouse has been still, and makes the next movement up for what is between them.
/// </summary>
/// <remarks>
///  <para>
///   TOS's pointer is the line-A variables GCURX and GCURY (Atari, S.A.L.A.D., Still Another Line A Document, 1987),
///   whose addresses in each version are those of the SDK's sources, <c>PointerX</c> and <c>PointerY</c>. A program that
///   takes the mouse for itself leaves them as they were, so once a movement does not change them the mouse gets the
///   host's movements alone, until they change again.
///  </para>
/// </remarks>
/// <param name="machine">The machine.</param>
/// <param name="tos">The version of TOS in its ROM, such as <c>1.04</c>.</param>
internal sealed class StPointer(StMachine machine, string tos)
{
    // How long after its last step the mouse is taken as still, 40 ms: its report's three bytes alone take 4 ms at 7812.5
    // baud, and the firmware and TOS have to get to them.
    private readonly long _settleClocks = (long)machine.Model.BoardClocksPerSecond / 25;

    private readonly long _stepClocks = (long)machine.Model.BoardClocksPerSecond / StKeyboard.MouseStepsPerSecond;

    // How far a pointer that follows the mouse is sure to have moved from where it was, as the firmware can drop a step
    // when a wheel turns back.
    private const int SureSteps = 4;

    // The steps further to go at the screen's edge, which stops the pointer, to make up for those the firmware dropped.
    private const int EdgeSteps = 8;

    // Where the version has GCURX, with GCURY after it, or 0 for one whose place is not known.
    private readonly uint _place = tos switch
    {
        "1.00" => 0x2882 - 0x01A2,
        "1.02" => 0x2882 - 0x0142,
        "1.04" => 0x2882,
        "1.06" or "1.62" => 0x2882 + 0x40,
        "2.05" => 0x2882 - 0x040C,
        "2.06" => 0x2882 - 0x01D8,
        _ => 0
    };

    // Where the pointer goes once the mouse has moved all its steps, and where TOS last had it.
    private (int X, int Y) _aim;
    private (int X, int Y) _seen;
    private long _lastStep;
    private bool _follows = true;

    /// <summary>
    ///  Gets the steps that bring TOS's pointer to a place.
    /// </summary>
    /// <param name="x">The place's column on the ST's screen, which can be off it.</param>
    /// <param name="y">The place's line.</param>
    /// <param name="steps">The steps right and down.</param>
    /// <returns>False when TOS's pointer does not follow the mouse, or where it is is not known.</returns>
    internal bool TryAim(int x, int y, out (int Right, int Down) steps)
    {
        steps = default;
        if (_place == 0) { return false; }
        StKeyboard keyboard = machine.Bus.Keyboard;
        (int width, int height) = Screen;
        (int right, int down) = (keyboard.PendingRight, keyboard.PendingDown);
        if ((right | down) == 0 && (long)machine.Clock - _lastStep >= _settleClocks)
        {
            (int X, int Y) now = (Word(_place), Word(_place + 2));

            // A program that takes the mouse can also keep something else there.
            if (now.X < 0 || now.X >= width || now.Y < 0 || now.Y >= height) { _follows = false; }
            else if (now != _seen) { _follows = true; }
            else if (Away(now) >= SureSteps) { _follows = false; }
            _seen = now;
            _aim = now;
        }

        x = Math.Clamp(x, 0, width - 1);
        y = Math.Clamp(y, 0, height - 1);
        steps = (Steps(_aim.X, x, width - 1, right), Steps(_aim.Y, y, height - 1, down));
        return _follows;
    }

    /// <summary>
    ///  Notes steps the mouse is about to be given.
    /// </summary>
    /// <param name="right">The steps right.</param>
    /// <param name="down">The steps down.</param>
    internal void Moved(int right, int down)
    {
        if ((right | down) == 0) { return; }
        StKeyboard keyboard = machine.Bus.Keyboard;
        (int width, int height) = Screen;
        _aim = (Math.Clamp(_aim.X + right, 0, width - 1), Math.Clamp(_aim.Y + down, 0, height - 1));
        int left = Math.Max(Math.Abs(keyboard.PendingRight + right), Math.Abs(keyboard.PendingDown + down));
        _lastStep = (long)machine.Clock + (left * _stepClocks);
    }

    // The steps from the aim to a place along one axis, past it at an edge. Any past the edge that are still to be moved
    // when the pointer turns back are made up for, as the way back would be that much short.
    private static int Steps(int from, int to, int last, int pending)
    {
        if (to == from) { return 0; }
        int steps = to - from;
        if (from == 0) { steps += Math.Clamp(-pending, 0, EdgeSteps); }
        else if (from == last) { steps -= Math.Clamp(pending, 0, EdgeSteps); }
        if (to == 0) { return steps - EdgeSteps; }
        return to == last ? steps + EdgeSteps : steps;
    }

    private int Away((int X, int Y) now) => Math.Max(Math.Abs(_aim.X - now.X), Math.Abs(_aim.Y - now.Y));

    private (int Width, int Height) Screen => machine.Bus.Shifter.Resolution switch
    {
        0 => (320, 200),
        1 => (640, 200),
        _ => (640, 400)
    };

    private int Word(uint address) => (short)((machine.Peek(address) << 8) | machine.Peek(address + 1));
}
