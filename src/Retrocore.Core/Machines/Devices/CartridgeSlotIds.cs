// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  Stable device identifiers for physical cartridge slots, not for the cartridge or image in them.
/// </summary>
public static class CartridgeSlotIds
{
    /// <summary>
    ///  The single slot on C64, VIC-20, ColecoVision, Atari ST and direct CoCo, an MSX's only or first slot, and the 8-bit
    ///  Atari's and the PCjr's left slot.
    /// </summary>
    public const string Cartridge = "cartridge";

    /// <summary>
    ///  The second slot of an MSX that has two, as the MSX2 and later models have, and the PCjr's right slot.
    /// </summary>
    public const string SecondCartridge = "cartridge2";

    /// <summary>
    ///  Atari 800's right slot; the 400 has no such slot.
    /// </summary>
    public const string RightCartridge = "rightCartridge";

    /// <summary>
    ///  CoCo's first Multi-Pak slot.
    /// </summary>
    public const string MultiPakSlot1 = "multiPakSlot1";

    /// <summary>
    ///  CoCo's second Multi-Pak slot.
    /// </summary>
    public const string MultiPakSlot2 = "multiPakSlot2";

    /// <summary>
    ///  CoCo's third Multi-Pak slot.
    /// </summary>
    public const string MultiPakSlot3 = "multiPakSlot3";

    /// <summary>
    ///  CoCo's fourth Multi-Pak slot.
    /// </summary>
    public const string MultiPakSlot4 = "multiPakSlot4";
}
