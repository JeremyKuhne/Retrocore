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
    // How long after its last step the mouse's report has surely reached TOS: its three bytes take 4 ms at 7812.5 baud,
    // and the firmware and TOS a little more.
    private const ulong SettleClocks = StMachine.ClocksPerSecond / 25;

    // The fewest steps that a pointer which follows the mouse is sure to have moved for, as the firmware can drop one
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
    private int _steps;
    private ulong _lastMove;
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
        if ((keyboard.PendingRight | keyboard.PendingDown) != 0) { _lastMove = machine.Clock; }
        else if (machine.Clock - _lastMove >= SettleClocks)
        {
            (int X, int Y) now = (Word(_place), Word(_place + 2));
            if (now != _seen) { _follows = true; }
            else if (_steps >= SureSteps) { _follows = false; }
            _seen = now;
            _aim = now;
            _steps = 0;
        }

        (int width, int height) = Screen;
        x = Math.Clamp(x, 0, width - 1);
        y = Math.Clamp(y, 0, height - 1);
        steps = (Steps(_aim.X, x, width - 1), Steps(_aim.Y, y, height - 1));
        return _follows;
    }

    /// <summary>
    ///  Notes steps the mouse was given.
    /// </summary>
    /// <param name="right">The steps right.</param>
    /// <param name="down">The steps down.</param>
    internal void Moved(int right, int down)
    {
        if ((right | down) == 0) { return; }
        (int width, int height) = Screen;
        (int X, int Y) aim = (Math.Clamp(_aim.X + right, 0, width - 1), Math.Clamp(_aim.Y + down, 0, height - 1));

        // Steps into the screen's edge move nothing.
        _steps += Math.Abs(aim.X - _aim.X) + Math.Abs(aim.Y - _aim.Y);
        _aim = aim;
        _lastMove = machine.Clock;
    }

    private static int Steps(int from, int to, int last)
    {
        if (to == from) { return 0; }
        if (to == 0) { return -from - EdgeSteps; }
        return to == last ? to - from + EdgeSteps : to - from;
    }

    private (int Width, int Height) Screen => machine.Bus.Shifter.Resolution switch
    {
        0 => (320, 200),
        1 => (640, 200),
        _ => (640, 400)
    };

    private int Word(uint address) => (short)((machine.Peek(address) << 8) | machine.Peek(address + 1));
}
