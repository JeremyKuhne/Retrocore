// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

/// <summary>
///  The control boards' logic PROMs, built from the manual's tables: the emulator's dispatch (U3), the task counter
///  (U38) and the bank switch (U51); the 3K RAM board's control (A37), built from its schematic; and the Alto I's
///  dispatch and control RAM's control. Each is byte-identical to its dump; the engine takes its dispatch and bank
///  switch from these.
/// </summary>
/// <remarks>
///  <para>
///   An image is one byte per address. A chip's address line An is the address's bit n, and its outputs are the
///   byte's bits from bit 0 up, in the order of the chip's output pins (the 3601's and 82S129's O1, the 82S23's B0).
///   The schematics' sheets are the 2K control board's (drawing 218094A, <c>218094A_CTL2K.pdf</c> in the plans
///   repository) and the 3K one's (<c>218094B_CTL3K.pdf</c>); the dumps are the Alto II XM set's.
///  </para>
///  <para>
///   <b>The dispatch, U3</b> (<c>2KCTL.U3</c>, also dumped as <c>C03</c>; <c>3KCONTR</c>'s "Emulator Address Modifiers"
///   sheet). A 256 x 4 PROM that gives <c>IDISP</c>'s and <c>ACSOURCE</c>'s dispatch when IR[0] is 0 (section 3.4; a
///   multiplexer gives the arithmetic instructions' 3-IR[8-9]). A0 is F2's bit 2, 0 for <c>IDISP</c> (15B) and 1 for
///   <c>ACSOURCE</c> (16B); A1 to A7 are IR[1] to IR[7] complemented. The outputs, NEXT[9] to NEXT[6] from bit 0, are
///   open collector and pull NEXT's bits low, so the image holds the value ORed onto NEXT complemented. The image
///   follows section 3.4's tables but for three of <c>ACSOURCE</c>'s: IR[3-7] = 1, 3 and 4 dispatch to 16B, not 5, 6
///   and 7. All of these are RAMTRAP, and ROM0's words for 5, 6 and 7 go on to its RAMTRAP; appendix G's list of known
///   bugs says of ACSOURCE that it "does not work precisely as documented".
///  </para>
///  <para>
///   <b>The task counter, U38</b> (<c>2KCTL.U38</c>, also dumped as <c>CTR</c>; <c>2KCONTR.SIL-9</c>). A 32 x 8
///   PROM addressed by the task count, CT1 (the low bit) on A0 to CT8 on A3 and A4 grounded. For count c it gives
///   c + 1 (mod 16) on RDCT8' to RDCT1' (bits 0-3, RDCT8 first) and c on NEXT[9]' to NEXT[6]' (bits 4-7, NEXT[9]
///   first), both complemented: the next count, and task c's starting address, task i starting at location i
///   (section 8.4). The upper 16 words, never addressed, are blank (0).
///  </para>
///  <para>
///   <b>The bank switch, U51</b> (SW1K, <c>SW1_U51_0180</c>; SW2K, <c>SW2_U51_0240</c>; SW3K, <c>SW3K_U51_0783</c>;
///   <c>2KCONTR.SIL-3</c>, <c>3KCONTR.SIL-3</c>). A 256 x 4 PROM that gives <c>SWMODE</c>'s next bank (section 8.4). A0
///   and A1 are the running bank's code, PC00 and PC10; A2 is NEXT[2]' on the 3K board and grounded on the 2K one; A3
///   to A6 are F1[3]', F1[2]', F1[1]' and F1[0] (gated by R, the RAM-related wiring); A7 is EMACT', 0 while the
///   emulator runs. The outputs are the next bank's code twice, PC1T and PC1F in bits 0-1 and PC0T and PC0F in bits
///   2-3: a multiplexer takes the T pair when NEXT[1] (of the address the switch goes to) is 1 and the F pair when it
///   is 0. A bank's code is PC1 PC0: 0 ROM0, 1 RAM0, 2 ROM1 (2K ROM) or RAM1 (3K RAM), 3 RAM2. With F1 = 10B
///   (<c>SWMODE</c>) in the emulator the next bank is section 8.4's table's; otherwise the running bank. For the code
///   its configuration doesn't have, SW1K gives ROM0 and SW2K takes 3 as ROM1's 2, also under <c>SWMODE</c>. The dumps
///   read this way give section 8.4's tables exactly, and show that, as 8.4 says, "Tasks other than the emulator cannot
///   switch banks". On the 2K board, A2's ground leaves the words with A2 = 1 unaddressed, and SW1K and SW2K leave them
///   blank.
///  </para>
///  <para>
///   <b>The 3K RAM's control, A37</b> (<c>3KCRAM.A37</c>, drawing 217812E, <c>217812E_CRAM3K.pdf</c>, sheet 8). A
///   256 x 4 PROM that starts the RAM functions. A0 is F1[0] and A1 to A3 are F1[1] to F1[3] complemented; A4 is
///   GoodTask, high in a RAM-related task; A5 is LRPCO, PC0 OR PC1, so high in any bank but ROM0; A6 is ExCont, from
///   the backplane; and A7 is NxtClkInh, high in the cycle after a <c>WRTRAM</c> or <c>RDRAM</c>. O1 is LRPCO, O2,
///   which goes nowhere, is low, and O3 and O4 are high, unless a RAM-related task has one of four functions:
///   <c>SWMODE</c> (10B) inverts O1, <c>RMR&lt;-</c> (13B) raises O2, <c>RDRAM</c> (12B) lowers O3 and <c>WRTRAM</c>
///   (11B) lowers O4, these two only when NxtClkInh is low, so that the held instruction doesn't start its function
///   again. With ExCont low every output is low.
///  </para>
///  <para>
///   <b>The Alto I's</b> (<c>AltoI_Schematics.pdf</c>, its control sheets 1 and 6 and control RAM sheet 1). Its task
///   counter is U38's twin (<c>CTR</c>). Its dispatch, <c>DP14</c>, has U3's address lines but gives NEXT[6] to NEXT[9]
///   from bit 0, and follows section 3.4's tables throughout: IR[3-7] = 1, 3 and 4 go to 5, 6 and 7, which the Alto II
///   lost. Its control RAM's control, <c>PRAM</c>, has A37's address lines and does the bank switch's work too, there
///   being two banks: O1 is the next bank, the running one's (LRPC0) unless a RAM-related task has <c>SWMODE</c>, so
///   any of those can switch banks, not the emulator alone. O2 falls for <c>RDRAM</c> and O3 for <c>WRTRAM</c>, but
///   not in the cycle that NxtClkInh holds, and O4 rises for <c>RMR&lt;-</c>. With ExCont low every output is high.
///  </para>
/// </remarks>
public static class AltoControlProms
{
    /// <summary>
    ///  The dispatch PROM's file in the Alto II XM dump.
    /// </summary>
    public const string DispatchFile = "2KCTL.U3.BIN";

    /// <summary>
    ///  The task counter PROM's file in the Alto II XM dump.
    /// </summary>
    public const string TaskCounterFile = "2KCTL.U38.BIN";

    /// <summary>
    ///  The 3K RAM board's control PROM's file in the Alto II XM dump.
    /// </summary>
    public const string RamControlFile = "3KCRAM.A37.BIN";

    /// <summary>
    ///  The dispatch PROM's file in the Alto I dump.
    /// </summary>
    public const string AltoIDispatchFile = "DP14.BIN";

    /// <summary>
    ///  The task counter PROM's file in the Alto I dump, the same bytes as the Alto II's.
    /// </summary>
    public const string AltoITaskCounterFile = "CTR.BIN";

    /// <summary>
    ///  The control RAM's control PROM's file in the Alto I dump.
    /// </summary>
    public const string AltoIRamControlFile = "PRAM.BIN";

    /// <summary>
    ///  ROM0's code in the bank switch PROMs.
    /// </summary>
    private const int Rom0Code = 0;

    private const int SwitchModeFunction = 0x8;

    /// <summary>
    ///  Gets the dispatch PROM, U3.
    /// </summary>
    public static ReadOnlySpan<byte> Dispatch => s_dispatch;

    private static readonly byte[] s_dispatch = BuildDispatch();
    private static readonly byte[] s_decodedDispatch = BuildDecodedDispatch();
    private static readonly byte[] s_altoIAcSourceDispatch = BuildAltoIAcSourceDispatch();

    /// <summary>
    ///  Gets the bank switch PROM's file in the Alto II XM dump for a configuration: SW1K's, SW2K's or SW3K's.
    /// </summary>
    /// <param name="configuration">The control store's configuration.</param>
    /// <returns>The file's name.</returns>
    public static string BankSwitchFile(AltoControlStoreConfiguration configuration) => configuration switch
    {
        AltoControlStoreConfiguration.OneKRam => "SW1_U51_0180.BIN",
        AltoControlStoreConfiguration.TwoKRom => "SW2_U51_0240.BIN",
        _ => "SW3K_U51_0783.BIN",
    };

    /// <summary>
    ///  Builds the task counter PROM, U38.
    /// </summary>
    /// <returns>The PROM's 32 bytes.</returns>
    public static byte[] BuildTaskCounter()
    {
        byte[] prom = new byte[32];
        for (int count = 0; count < 16; count++)
        {
            int next = (count + 1) & 0xF;
            prom[count] = (byte)~(ReverseNibble(next) | (count << 4));
        }

        return prom;
    }

    /// <summary>
    ///  Builds the 3K RAM board's control PROM, A37.
    /// </summary>
    /// <returns>The PROM's 256 bytes.</returns>
    public static byte[] BuildRamControl()
    {
        byte[] prom = new byte[256];
        for (int address = 0; address < prom.Length; address++)
        {
            if ((address & 0x40) == 0)
            {
                continue;
            }

            int function1 = ReverseNibble((address & 0xF) ^ 0xE);
            bool goodTask = (address & 0x10) != 0;
            int ramRuns = (address >> 5) & 1;
            bool held = (address & 0x80) != 0;
            prom[address] = (byte)((goodTask, function1) switch
            {
                (true, SwitchModeFunction) => 0xC | (ramRuns ^ 1),
                (true, 0x9) when !held => 0x4 | ramRuns,
                (true, 0xA) when !held => 0x8 | ramRuns,
                (true, 0xB) => 0xE | ramRuns,
                _ => 0xC | ramRuns,
            });
        }

        return prom;
    }

    /// <summary>
    ///  Builds the Alto I's dispatch PROM, DP14.
    /// </summary>
    /// <returns>The PROM's 256 bytes.</returns>
    public static byte[] BuildAltoIDispatch()
    {
        byte[] prom = new byte[256];
        for (int address = 0; address < prom.Length; address++)
        {
            int ir = ReverseBits7(~address >> 1 & 0x7F) << 8;
            int value = (address & 1) != 0 ? AcSourceTableDispatch(ir) : IrDispatch(ir);
            prom[address] = (byte)ReverseNibble(~value & 0xF);
        }

        return prom;
    }

    /// <summary>
    ///  Builds the Alto I's control RAM's control PROM, PRAM.
    /// </summary>
    /// <returns>The PROM's 256 bytes.</returns>
    public static byte[] BuildAltoIRamControl()
    {
        byte[] prom = new byte[256];
        for (int address = 0; address < prom.Length; address++)
        {
            if ((address & 0x40) == 0)
            {
                prom[address] = 0xF;
                continue;
            }

            int function1 = ReverseNibble((address & 0xF) ^ 0xE);
            bool goodTask = (address & 0x10) != 0;
            int bank = (address >> 5) & 1;
            bool held = (address & 0x80) != 0;
            prom[address] = (byte)((goodTask, function1) switch
            {
                (true, SwitchModeFunction) => 0x6 | (bank ^ 1),
                (true, 0x9) when !held => 0x2 | bank,
                (true, 0xA) when !held => 0x4 | bank,
                (true, 0xB) => 0xE | bank,
                _ => 0x6 | bank,
            });
        }

        return prom;
    }

    /// <summary>
    ///  Builds the bank switch PROM, U51, for a configuration: SW1K for the 1K RAM, SW2K for the 2K ROM and SW3K for
    ///  the 3K RAM.
    /// </summary>
    /// <param name="configuration">The control store's configuration.</param>
    /// <returns>The PROM's 256 bytes.</returns>
    public static byte[] BuildBankSwitch(AltoControlStoreConfiguration configuration)
    {
        byte[] prom = new byte[256];
        for (int address = 0; address < prom.Length; address++)
        {
            int code = address & 3;
            bool next2 = (address & 4) == 0;
            int function = ((address >> 3) & 0xF) ^ 0x7;
            bool emulator = (address & 0x80) == 0;

            if (configuration != AltoControlStoreConfiguration.ThreeKRam && !next2)
            {
                // A2 is grounded on the 2K board.
                continue;
            }

            if (emulator && function == SwitchModeFunction)
            {
                prom[address] = Outputs(
                    Switch(configuration, code, next1: true, next2),
                    Switch(configuration, code, next1: false, next2));
            }
            else
            {
                int stay = Stay(configuration, code);
                prom[address] = Outputs(stay, stay);
            }
        }

        return prom;
    }

    /// <summary>
    ///  Reads the dispatch for an instruction with IR[0] = 0 from a dispatch PROM.
    /// </summary>
    /// <param name="prom">The dispatch PROM.</param>
    /// <param name="acSource">True for <c>ACSOURCE</c>, false for <c>IDISP</c>.</param>
    /// <param name="ir">The instruction register.</param>
    /// <returns>The value ORed onto NEXT, 0-17B.</returns>
    public static int DispatchFor(ReadOnlySpan<byte> prom, bool acSource, ushort ir)
    {
        int address = (acSource ? 1 : 0) | ((ReverseBits7(~ir >> 8) & 0x7F) << 1);
        return ~prom[address] & 0xF;
    }

    /// <summary>
    ///  Reads the pre-decoded dispatch for an instruction with IR[0] = 0 from the built-in dispatch PROM, U3.
    /// </summary>
    /// <param name="acSource">True for <c>ACSOURCE</c>, false for <c>IDISP</c>.</param>
    /// <param name="ir">The instruction register.</param>
    /// <returns>The value ORed onto NEXT, 0-17B.</returns>
    internal static int DispatchBuiltIn(bool acSource, ushort ir) =>
        s_decodedDispatch[((ir >> 7) & 0xFE) | (acSource ? 1 : 0)];

    /// <summary>
    ///  Reads the Alto I's <c>ACSOURCE</c> dispatch for an instruction with IR[0] = 0.
    /// </summary>
    /// <param name="ir">The instruction register.</param>
    /// <returns>The value ORed onto NEXT, 0-17B.</returns>
    internal static int AltoIAcSourceDispatchBuiltIn(ushort ir) => s_altoIAcSourceDispatch[ir >> 8];

    /// <summary>
    ///  Reads <c>SWMODE</c>'s next bank from a bank switch PROM. SW1K's, for the emulator, is what the Alto I's control
    ///  PROM does for every RAM-related task.
    /// </summary>
    /// <param name="prom">The bank switch PROM.</param>
    /// <param name="configuration">The configuration, to name the bank codes.</param>
    /// <param name="emulator">Whether the emulator is the running task.</param>
    /// <param name="current">The bank the task runs in.</param>
    /// <param name="next">The 10-bit address the task goes to.</param>
    /// <returns>The bank the task goes on in.</returns>
    public static AltoMicrocodeBank SwitchBank(
        ReadOnlySpan<byte> prom,
        AltoControlStoreConfiguration configuration,
        bool emulator,
        AltoMicrocodeBank current,
        int next)
    {
        int address = Code(current)
            | (configuration == AltoControlStoreConfiguration.ThreeKRam && (next & 0x80) == 0 ? 4 : 0)
            | ((SwitchModeFunction ^ 0x7) << 3)
            | (emulator ? 0 : 0x80);

        int outputs = prom[address];
        int code = (next & 0x100) != 0
            ? ((outputs & 1) << 1) | ((outputs >> 2) & 1)
            : (outputs & 2) | ((outputs >> 3) & 1);

        return Bank(configuration, code);
    }

    private static byte[] BuildDispatch()
    {
        byte[] prom = new byte[256];
        for (int address = 0; address < prom.Length; address++)
        {
            // A1-A7 are IR[1]-IR[7] complemented, IR[1] (bit 14 of the register) on A1.
            int ir = ReverseBits7(~address >> 1 & 0x7F) << 8;
            int value = (address & 1) != 0 ? AcSourceDispatch(ir) : IrDispatch(ir);
            prom[address] = (byte)(~value & 0xF);
        }

        return prom;
    }

    /// <summary>
    ///  Section 3.4's <c>IDISP</c> table for IR[0] = 0.
    /// </summary>
    private static int IrDispatch(int ir)
    {
        switch ((ir >> 13) & 3)
        {
            case 0:
                return (ir >> 11) & 3;
            case 1:
                return 4;
            case 2:
                return 5;
        }

        int function = (ir >> 8) & 0xF;
        return function switch
        {
            0 => 1,
            1 => 0,
            6 => 0xE,
            0xE => 6,
            _ => function,
        };
    }

    /// <summary>
    ///  Section 3.4's <c>ACSOURCE</c> table for IR[0] = 0, as the PROM has it: IR[3-7] = 1, 3 and 4, which the table
    ///  sends to 5, 6 and 7, go with the other RAMTRAPs to 16B.
    /// </summary>
    private static int AcSourceDispatch(int ir)
    {
        if (((ir >> 13) & 3) != 3)
        {
            return (ir >> 10) & 1;
        }

        return ((ir >> 8) & 0x1F) switch
        {
            0 => 2,
            2 => 3,
            9 or 10 => 4,
            0xE => 1,
            0x1F => 0xF,
            _ => 0xE,
        };
    }

    /// <summary>
    ///  Section 3.4's <c>ACSOURCE</c> table for IR[0] = 0, as it is written and the Alto I's PROM has it.
    /// </summary>
    private static int AcSourceTableDispatch(int ir) => ((ir >> 8) & 0x7F) switch
    {
        0x61 => 5,
        0x63 => 6,
        0x64 => 7,
        _ => AcSourceDispatch(ir),
    };

    private static byte[] BuildAltoIAcSourceDispatch()
    {
        byte[] dispatch = new byte[128];
        for (int high = 0; high < dispatch.Length; high++)
        {
            dispatch[high] = (byte)AcSourceTableDispatch(high << 8);
        }

        return dispatch;
    }

    /// <summary>
    ///  Section 8.4's tables, by bank code.
    /// </summary>
    private static int Switch(AltoControlStoreConfiguration configuration, int code, bool next1, bool next2)
    {
        const int Ram0 = 1, Second = 2, Ram2 = 3;
        switch (configuration)
        {
            case AltoControlStoreConfiguration.OneKRam:
                return code == Rom0Code ? Ram0 : Rom0Code;
            case AltoControlStoreConfiguration.TwoKRom:
                // NEXT[1] = 0 or 1: ROM0 goes to RAM0 or ROM1, RAM0 to ROM0 or ROM1, ROM1 to ROM0 or RAM0.
                return code switch
                {
                    Rom0Code => next1 ? Second : Ram0,
                    Ram0 => next1 ? Second : Rom0Code,
                    _ => next1 ? Ram0 : Rom0Code,
                };

            default:
                if (!next1)
                {
                    return next2 ? (code == Ram2 ? Second : Ram2) : (code == Rom0Code ? Ram0 : Rom0Code);
                }

                return code switch
                {
                    Rom0Code => next2 ? Ram0 : Second,
                    Ram0 => Second,
                    _ => Ram0,
                };
        }
    }

    // The bank a task stays in outside SWMODE: the 1K RAM's PROM gives ROM0 for the codes it lacks, the 2K ROM's
    // takes code 3 as ROM1's.
    private static int Stay(AltoControlStoreConfiguration configuration, int code) => configuration switch
    {
        AltoControlStoreConfiguration.OneKRam => code < 2 ? code : Rom0Code,
        AltoControlStoreConfiguration.TwoKRom => code == 3 ? 2 : code,
        _ => code,
    };

    // PC1T, PC1F, PC0T and PC0F: the code for NEXT[1] = 1, then for NEXT[1] = 0, high bit and low bit.
    private static byte Outputs(int whenNext1, int whenNext0)
    {
        int pc1 = ((whenNext1 >> 1) & 1) | (whenNext0 & 2);
        int pc0 = (whenNext1 & 1) | ((whenNext0 & 1) << 1);
        return (byte)(pc1 | (pc0 << 2));
    }

    private static int Code(AltoMicrocodeBank bank) => bank switch
    {
        AltoMicrocodeBank.Rom0 => 0,
        AltoMicrocodeBank.Ram0 => 1,
        AltoMicrocodeBank.Rom1 or AltoMicrocodeBank.Ram1 => 2,
        _ => 3,
    };

    private static AltoMicrocodeBank Bank(AltoControlStoreConfiguration configuration, int code) => code switch
    {
        0 => AltoMicrocodeBank.Rom0,
        1 => AltoMicrocodeBank.Ram0,
        2 => configuration == AltoControlStoreConfiguration.TwoKRom ? AltoMicrocodeBank.Rom1 : AltoMicrocodeBank.Ram1,
        _ => AltoMicrocodeBank.Ram2,
    };

    private static byte[] BuildDecodedDispatch()
    {
        byte[] decoded = new byte[256];
        for (int high = 0; high < 128; high++)
        {
            ushort ir = (ushort)(high << 8);
            decoded[high << 1] = (byte)DispatchFor(s_dispatch, acSource: false, ir);
            decoded[(high << 1) | 1] = (byte)DispatchFor(s_dispatch, acSource: true, ir);
        }

        return decoded;
    }

    private static int ReverseNibble(int value) =>
        ((value & 1) << 3) | ((value & 2) << 1) | ((value & 4) >> 1) | ((value & 8) >> 3);

    private static int ReverseBits7(int value)
    {
        int bits = value & 0x7F;
        bits = ((bits & 0x55) << 1) | ((bits >> 1) & 0x55);
        bits = ((bits & 0x33) << 2) | ((bits >> 2) & 0x33);
        bits = ((bits & 0x0F) << 4) | ((bits >> 4) & 0x0F);
        return bits >> 1;
    }
}
