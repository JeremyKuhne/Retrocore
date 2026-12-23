// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  The memory address interface board's I/O decode PROMs, A65 and A64 (<c>MADR.A65</c>, <c>MADR.A64</c>), built from
///  the board's schematic and the manual's I/O addresses: what a reference to 177000B-177037B reads, and which
///  register it strobes. Each is byte-identical to its dump.
/// </summary>
/// <remarks>
///  <para>
///   The sheet is the extended memory board's "I/O Address Decode" (drawing 216645B, sheet 7, <c>216645B_AIM_XM.pdf</c>
///   in the plans repository). Both are 3601s, 256 x 4; an image has a byte for each address, whose bit n is address
///   line An, with O1 in the byte's bit 0. In both, A7 is IOREF (MAR[0-6] all ones, the I/O page), A2 is high when
///   MAR[7-10] are 0, and A3 to A6 are MAR[12] to MAR[15].
///  </para>
///  <para>
///   <b>A65</b> chooses what drives the bus on <c>&lt;-MD</c>. A0 is MAR[11] and A1 is KEYSEL, a pin of the keyboard's
///   connector that is high when nothing pulls it down. O1 to O3 are the input that sixteen 8-to-1 multiplexers take
///   (sheets 14 and 15), O1 the low bit, and O4, INTIO, enables them and keeps the memory's data off the bus: 7 is
///   XBUS (177020B-177023B), 5 MEAR (177024B) and 4 UTILIN (177030B-177033B). The keyboard, 177034B-177037B, is 6, the
///   connector's sixteen lines, when KEYSEL is high, and otherwise 3 to 0, one for each word that the encoded
///   keyboard's latches hold (<see cref="AltoEncodedKeyboardProms"/>). Any other address gives 7 without INTIO.
///  </para>
///  <para>
///   <b>A64</b> strobes the registers. A0 is STORE and A1 is MAR[11]. O1 loads UTILOUT, on a store into 177016B or
///   177017B. O2 puts MESR on the bus, and resets it on a store, at 177025B. O3, low, is XREG' on the utility
///   connector, at 177020B-177023B for a fetch or a store. O4 loads MECR, on a store into 177026B: nothing puts MECR on
///   the bus, so it can't be read.
///  </para>
/// </remarks>
public static class AltoIoDecodeProms
{
    /// <summary>
    ///  The input selection PROM's file in the Alto II XM dump.
    /// </summary>
    public const string SelectFile = "MADR.A65.BIN";

    /// <summary>
    ///  The register strobe PROM's file in the Alto II XM dump.
    /// </summary>
    public const string StrobeFile = "MADR.A64.BIN";

    private const int Store = 0x01;
    private const int KeySelect = 0x02;

    private const int SelectNothing = 0x7;
    private const int InternalInput = 0x8;

    private const int StrobeUtilityOut = 0x1;
    private const int StrobeErrorStatus = 0x2;
    private const int NoExternalRegister = 0x4;
    private const int StrobeErrorControl = 0x8;

    /// <summary>
    ///  Builds the input selection PROM, A65.
    /// </summary>
    /// <returns>The PROM's 256 bytes.</returns>
    public static byte[] BuildSelect()
    {
        byte[] prom = new byte[256];
        for (int address = 0; address < prom.Length; address++)
        {
            bool connectorKeyboard = (address & KeySelect) != 0;
            prom[address] = (byte)(IoAddress(address, (address & 1) != 0) switch
            {
                >= 0xFE10 and <= 0xFE13 => InternalInput | 7,
                AltoMemory.ErrorAddress => InternalInput | 5,
                >= AltoMouse.UtilityInAddress and < AltoKeyboard.Address => InternalInput | 4,
                >= AltoKeyboard.Address and <= 0xFE1F when connectorKeyboard => InternalInput | 6,
                >= AltoKeyboard.Address and <= 0xFE1F and int word => InternalInput | (0xFE1F - word),
                _ => SelectNothing,
            });
        }

        return prom;
    }

    /// <summary>
    ///  Builds the register strobe PROM, A64.
    /// </summary>
    /// <returns>The PROM's 256 bytes.</returns>
    public static byte[] BuildStrobe()
    {
        byte[] prom = new byte[256];
        for (int address = 0; address < prom.Length; address++)
        {
            bool store = (address & Store) != 0;
            prom[address] = (byte)(IoAddress(address, (address & 2) != 0) switch
            {
                AltoMouse.UtilityOutAddress or AltoMouse.UtilityOutAddress + 1 when store =>
                    NoExternalRegister | StrobeUtilityOut,
                >= 0xFE10 and <= 0xFE13 => 0,
                AltoMemory.ErrorStatus => NoExternalRegister | StrobeErrorStatus,
                AltoMemory.ErrorControl when store => NoExternalRegister | StrobeErrorControl,
                _ => NoExternalRegister,
            });
        }

        return prom;
    }

    // The I/O address that a PROM address stands for, or -1 for one that isn't in 177000B-177037B.
    private static int IoAddress(int address, bool mar11) => (address & 0x84) != 0x84
        ? -1
        : AltoMemory.IoPage
            | (mar11 ? 0x10 : 0)
            | ((address & 0x08) != 0 ? 0x08 : 0)
            | ((address & 0x10) != 0 ? 0x04 : 0)
            | ((address & 0x20) != 0 ? 0x02 : 0)
            | ((address & 0x40) != 0 ? 0x01 : 0);
}
