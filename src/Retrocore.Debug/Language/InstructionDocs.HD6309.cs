// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6809;
using Retrocore.Isa;

namespace Retrocore.Debug.Language;

internal static partial class InstructionDocs
{
    // What each instruction the HD6309 adds does, and those of the MC6809's that do more there.
    private static readonly Dictionary<string, string> s_hd6309 = new(StringComparer.OrdinalIgnoreCase)
    {
        ["ADCD"] = "Adds a 16-bit value and the carry to D.",
        ["ADCR"] = "Adds the first register and the carry to the second.",
        ["ADDE"] = "Adds the operand to E.",
        ["ADDF"] = "Adds the operand to F.",
        ["ADDR"] = "Adds the first register to the second.",
        ["ADDW"] = "Adds a 16-bit value to W.",
        ["AIM"] = "ANDs an immediate mask into memory.",
        ["ANDD"] = "ANDs a 16-bit value into D.",
        ["ANDR"] = "ANDs the first register into the second.",
        ["ASLD"] = "Shifts D left one bit; bit 15 goes to C.",
        ["ASRD"] = "Arithmetic right shift of D; bit 15 is kept and bit 0 goes to C.",
        ["BAND"] = "ANDs a bit of a direct-page byte into a bit of CC, A or B.",
        ["BEOR"] = "Exclusive-ORs a bit of a direct-page byte into a bit of CC, A or B.",
        ["BIAND"] = "ANDs the inverse of a bit of a direct-page byte into a bit of CC, A or B.",
        ["BIEOR"] = "Exclusive-ORs the inverse of a bit of a direct-page byte into a bit of CC, A or B.",
        ["BIOR"] = "ORs the inverse of a bit of a direct-page byte into a bit of CC, A or B.",
        ["BITD"] = "Tests a 16-bit value against D (D AND operand, result discarded).",
        ["BITMD"] =
            "Tests MD's trap bits, 6 (undefined instruction) and 7 (division by zero), against the operand, "
                + "and clears those tested.",
        ["BOR"] = "ORs a bit of a direct-page byte into a bit of CC, A or B.",
        ["CLRD"] = "Clears D to zero.",
        ["CLRE"] = "Clears E to zero.",
        ["CLRF"] = "Clears F to zero.",
        ["CLRW"] = "Clears W to zero.",
        ["CMPE"] = "Compares E with the operand (E - operand).",
        ["CMPF"] = "Compares F with the operand (F - operand).",
        ["CMPR"] = "Compares the second register with the first (second - first).",
        ["CMPW"] = "Compares W with a 16-bit value.",
        ["COMD"] = "One's-complements D and sets C.",
        ["COME"] = "One's-complements E and sets C.",
        ["COMF"] = "One's-complements F and sets C.",
        ["COMW"] = "One's-complements W and sets C.",
        ["CWAI"] =
            "ANDs CC with immediate, sets E, stacks all registers on S (E and F too in native mode), and waits "
                + "for an interrupt.",
        ["DECD"] = "Decrements D.",
        ["DECE"] = "Decrements E.",
        ["DECF"] = "Decrements F.",
        ["DECW"] = "Decrements W.",
        ["DIVD"] =
            "Signed divide of D by an 8-bit value: the quotient goes to B and the remainder to A. Dividing by "
                + "zero traps through $FFF0.",
        ["DIVQ"] =
            "Signed divide of Q by a 16-bit value: the quotient goes to W and the remainder to D. Dividing by "
                + "zero traps through $FFF0.",
        ["EIM"] = "Exclusive-ORs an immediate mask into memory.",
        ["EORD"] = "Exclusive-ORs a 16-bit value into D.",
        ["EORR"] = "Exclusive-ORs the first register into the second.",
        ["EXG"] = "Exchanges two registers.",
        ["INCD"] = "Increments D.",
        ["INCE"] = "Increments E.",
        ["INCF"] = "Increments F.",
        ["INCW"] = "Increments W.",
        ["LDBT"] = "Loads a bit of CC, A or B from a bit of a direct-page byte.",
        ["LDE"] = "Loads E from the operand.",
        ["LDF"] = "Loads F from the operand.",
        ["LDMD"] =
            "Loads MD's mode bits: bit 0 selects native mode, and bit 1 has FIRQ stack every register as IRQ "
                + "does.",
        ["LDQ"] = "Loads Q (A:B:E:F) from the operand.",
        ["LDW"] = "Loads W (E:F) from the operand.",
        ["LSLD"] = "Logical left shift of D (synonym of ASLD).",
        ["LSRD"] = "Logical right shift of D; 0 enters bit 15 and bit 0 goes to C.",
        ["LSRW"] = "Logical right shift of W; 0 enters bit 15 and bit 0 goes to C.",
        ["MULD"] = "Signed 16x16 multiply: Q = D * operand.",
        ["NEGD"] = "Two's-complements D.",
        ["OIM"] = "ORs an immediate mask into memory.",
        ["ORD"] = "ORs a 16-bit value into D.",
        ["ORR"] = "ORs the first register into the second.",
        ["PSHSW"] = "Pushes W onto the system stack S.",
        ["PSHUW"] = "Pushes W onto the user stack U.",
        ["PULSW"] = "Pulls W from the system stack S.",
        ["PULUW"] = "Pulls W from the user stack U.",
        ["ROLD"] = "Rotates D left through C.",
        ["ROLW"] = "Rotates W left through C.",
        ["RORD"] = "Rotates D right through C.",
        ["RORW"] = "Rotates W right through C.",
        ["RTI"] =
            "Returns from an interrupt: pulls CC, then all registers if E is set (E and F too in native mode), "
                + "then PC.",
        ["SBCD"] = "Subtracts a 16-bit value and borrow C from D.",
        ["SBCR"] = "Subtracts the first register and borrow C from the second.",
        ["SEXW"] = "Sign-extends W into Q.",
        ["STBT"] = "Stores a bit of CC, A or B into a bit of a direct-page byte.",
        ["STE"] = "Stores E to memory.",
        ["STF"] = "Stores F to memory.",
        ["STQ"] = "Stores Q (A:B:E:F) to memory.",
        ["STW"] = "Stores W (E:F) to memory.",
        ["SUBE"] = "Subtracts the operand from E.",
        ["SUBF"] = "Subtracts the operand from F.",
        ["SUBR"] = "Subtracts the first register from the second.",
        ["SUBW"] = "Subtracts a 16-bit value from W.",
        ["SWI"] =
            "Software interrupt: sets E, stacks all registers on S (E and F too in native mode), sets I and F, "
                + "and vectors via $FFFA.",
        ["SWI2"] =
            "Software interrupt 2: sets E, stacks all registers on S (E and F too in native mode), and vectors "
                + "via $FFF4.",
        ["SWI3"] =
            "Software interrupt 3: sets E, stacks all registers on S (E and F too in native mode), and vectors "
                + "via $FFF2.",
        ["TFM"] =
            "Copies W bytes from the address in the first register to the address in the second, stepping "
                + "those marked + or -; W ends zero. An interrupt can come between bytes.",
        ["TFR"] = "Copies one register to another.",
        ["TIM"] = "Tests memory against an immediate mask (memory AND mask, result discarded).",
        ["TSTD"] = "Tests D for negative or zero.",
        ["TSTE"] = "Tests E for negative or zero.",
        ["TSTF"] = "Tests F for negative or zero.",
        ["TSTW"] = "Tests W for negative or zero."
    };

    /// <summary>
    ///  Gets whether an instruction set is the MC6809's or the HD6309's, which has its instructions and more.
    /// </summary>
    /// <param name="set">The instruction set.</param>
    /// <returns>Whether it is one of the two.</returns>
    internal static bool IsM6809(InstructionSet set) =>
        ReferenceEquals(set.Description, M6809Isa.Description)
            || ReferenceEquals(set.Description, HD6309Isa.Description);

    // What a mnemonic does on the set's CPU, or null for one it does not have: the HD6309 has none of the MC6809's
    // undocumented instructions, whose opcodes trap or are its own instructions.
    private static string? M6809Summary(string mnemonic, InstructionSet set)
    {
        bool hd6309 = ReferenceEquals(set.Description, HD6309Isa.Description);
        if (hd6309 && set.GetMnemonic(mnemonic) == InstructionSet.UnknownMnemonic) { return null; }
        return hd6309 && s_hd6309.TryGetValue(mnemonic, out string? added)
            ? added
            : s_m6809.GetValueOrDefault(mnemonic);
    }
}
