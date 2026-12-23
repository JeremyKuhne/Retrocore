// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.AtariST;

/// <summary>
///  The Mega STE's system control unit, the TT's chip: it joins the machine's interrupts and the VME slot's, each
///  behind a mask, and can make two itself.
/// </summary>
/// <remarks>
///  <para>
///   Its registers are the odd bytes from <c>$FF8E01</c> [1, section 11.5 and the memory map] [2]: the mask of the
///   system's interrupts, bit 2 for level 2 and so on; what waits at them, before the mask; bit 0 of the next makes
///   an interrupt of level 1, and of the one after of level 3; two that hold a byte for programs; and the slot's mask
///   and state. The 68901's level 6 and the serial controller's level 5 also go to the slot's lines [3], where the
///   slot's mask, not the system's, holds them; so does its own level 3. TOS 2.06 enables them so.
///  </para>
///  <para>
///   Power-up and the reset switch clear the registers, but the two bytes only power-up [1]. The chip's reset pin has
///   the board's power-up line, which the switch pulls and the <c>RESET</c> instruction doesn't [3].
///  </para>
///  <para>
///   References: [1] <em>TT030 Hardware Reference Manual</em> (Atari, June 1990); [2] <em>The Atari Compendium</em>
///   (SDS, 1992), appendix B; [3] the Mega STE's schematic, revision 2 (Atari, 25 April 1990), sheets 2 and 8.
///  </para>
/// </remarks>
public sealed class MegaSteControlUnit
{
    private const int LevelSoftware = 1;
    private const int LevelHorizontal = 2;
    private const int LevelSlotSoftware = 3;
    private const int LevelVertical = 4;
    private const int LevelSerial = 5;
    private const int LevelMfp = 6;

    private byte _softwareInterrupt;
    private byte _slotInterrupt;
    private byte _general1;
    private byte _general2;
    private byte _systemState;
    private byte _slotState;

    /// <summary>
    ///  Gets the mask of the system's interrupts: a bit that is set lets its level through.
    /// </summary>
    public byte SystemMask { get; private set; }

    /// <summary>
    ///  Gets the mask of the VME slot's interrupts, with levels 5 and 6.
    /// </summary>
    public byte SlotMask { get; private set; }

    /// <summary>
    ///  Gets the highest level that waits and that its mask lets through, or 0.
    /// </summary>
    public int Level { get; private set; }

    /// <summary>
    ///  Takes the levels of the lines.
    /// </summary>
    /// <param name="horizontal">Whether horizontal blanking's interrupt waits.</param>
    /// <param name="vertical">Whether vertical blanking's does.</param>
    /// <param name="serial">Whether the serial controller requests one.</param>
    /// <param name="mfp">Whether the 68901 does.</param>
    internal void SetLines(bool horizontal, bool vertical, bool serial, bool mfp)
    {
        int system = (_softwareInterrupt << LevelSoftware) | Bit(horizontal, LevelHorizontal);
        _systemState = (byte)(system | Bit(vertical, LevelVertical));

        int slot = (_slotInterrupt << LevelSlotSoftware) | Bit(serial, LevelSerial);
        _slotState = (byte)(slot | Bit(mfp, LevelMfp));
        int waiting = (_systemState & SystemMask) | (_slotState & SlotMask);
        Level = waiting == 0 ? 0 : int.Log2(waiting);
    }

    /// <summary>
    ///  Reads one of the registers.
    /// </summary>
    /// <param name="register">Its number, from 0 for the one at <c>$FF8E01</c> to 7.</param>
    /// <returns>Its value; the bits a register doesn't have read as 0.</returns>
    internal byte Read(int register) => register switch
    {
        0 => SystemMask,
        1 => _systemState,
        2 => _softwareInterrupt,
        3 => _slotInterrupt,
        4 => _general1,
        5 => _general2,
        6 => SlotMask,
        _ => _slotState
    };

    /// <summary>
    ///  Writes one of the registers. <see cref="SetLines"/> then has to follow for <see cref="Level"/>.
    /// </summary>
    /// <param name="register">Its number, from 0 for the one at <c>$FF8E01</c> to 7.</param>
    /// <param name="value">The value.</param>
    internal void Write(int register, byte value)
    {
        switch (register)
        {
            case 0:
                SystemMask = (byte)(value & 0xFE);
                break;
            case 2:
                _softwareInterrupt = (byte)(value & 1);
                break;
            case 3:
                _slotInterrupt = (byte)(value & 1);
                break;
            case 4:
                _general1 = value;
                break;
            case 5:
                _general2 = value;
                break;
            case 6:
                SlotMask = (byte)(value & 0xFE);
                break;
        }
    }

    /// <summary>
    ///  Resets it as the reset switch does.
    /// </summary>
    internal void Reset()
    {
        SystemMask = 0;
        SlotMask = 0;
        _softwareInterrupt = 0;
        _slotInterrupt = 0;
    }

    private static int Bit(bool isSet, int level) => isSet ? 1 << level : 0;
}
