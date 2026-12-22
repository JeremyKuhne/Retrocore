// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6809;
using Retrocore.Isa;
using System.Globalization;

namespace Retrocore.Tests;

/// <summary>
///  The HD6309's instruction times in both modes against the programming card in "The 6309 Book" (Burke &amp; Burke,
///  appendix A), and against the "HD63B09EP Technical Reference Guide" (Simpson and DeKok) where the two differ.
/// </summary>
[TestClass]
public sealed class HD6309CycleTests
{
    // Each instruction's opcode with its emulation and native mode cycles; an indexed one's are for ,X. SEXW, EIM ,X,
    // TIM extended, CLRW and the inherent instructions of D, E and F are the Guide's, the TIM from its opcode table, as
    // its other tables have the card's 5. The card's NEGW, ASRW and ASLW are left out: the Guide does not have them.
    private const string Card = """
        00 6/5  01 6/6  02 6/6  03 6/5  04 6/5  05 6/6  06 6/5  07 6/5
        08 6/5  09 6/5  0A 6/5  0B 6/6  0C 6/5  0D 6/4  0E 3/2  0F 6/5
        12 2/1  14 4/4  16 5/4  17 9/7  19 2/1  1A 3/2  1C 3/3  1D 2/1
        1E 8/5  1F 6/4
        20 3/3  21 3/3  22 3/3  23 3/3  24 3/3  25 3/3  26 3/3  27 3/3
        28 3/3  29 3/3  2A 3/3  2B 3/3  2C 3/3  2D 3/3  2E 3/3  2F 3/3
        30 4/4  31 4/4  32 4/4  33 4/4  39 5/4  3A 3/1  3D 11/10  3F 19/21
        40 2/1  43 2/1  44 2/1  46 2/1  47 2/1  48 2/1  49 2/1  4A 2/1
        4C 2/1  4D 2/1  4F 2/1
        50 2/1  53 2/1  54 2/1  56 2/1  57 2/1  58 2/1  59 2/1  5A 2/1
        5C 2/1  5D 2/1  5F 2/1
        60 6/6  61 7/7  62 7/7  63 6/6  64 6/6  65 7/7  66 6/6  67 6/6
        68 6/6  69 6/6  6A 6/6  6B 7/7  6C 6/6  6D 6/5  6E 3/3  6F 6/6
        70 7/6  71 7/7  72 7/7  73 7/6  74 7/6  75 7/7  76 7/6  77 7/6
        78 7/6  79 7/6  7A 7/6  7B 7/7  7C 7/6  7D 7/5  7E 4/3  7F 7/6
        80 2/2  81 2/2  82 2/2  83 4/3  84 2/2  85 2/2  86 2/2  88 2/2
        89 2/2  8A 2/2  8B 2/2  8C 4/3  8D 7/6  8E 3/3
        90 4/3  91 4/3  92 4/3  93 6/4  94 4/3  95 4/3  96 4/3  97 4/3
        98 4/3  99 4/3  9A 4/3  9B 4/3  9C 6/4  9D 7/6  9E 5/4  9F 5/4
        A0 4/4  A1 4/4  A2 4/4  A3 6/5  A4 4/4  A5 4/4  A6 4/4  A7 4/4
        A8 4/4  A9 4/4  AA 4/4  AB 4/4  AC 6/5  AD 7/6  AE 5/5  AF 5/5
        B0 5/4  B1 5/4  B2 5/4  B3 7/5  B4 5/4  B5 5/4  B6 5/4  B7 5/4
        B8 5/4  B9 5/4  BA 5/4  BB 5/4  BC 7/5  BD 8/7  BE 6/5  BF 6/5
        C0 2/2  C1 2/2  C2 2/2  C3 4/3  C4 2/2  C5 2/2  C6 2/2  C8 2/2
        C9 2/2  CA 2/2  CB 2/2  CC 3/3  CD 5/5  CE 3/3
        D0 4/3  D1 4/3  D2 4/3  D3 6/4  D4 4/3  D5 4/3  D6 4/3  D7 4/3
        D8 4/3  D9 4/3  DA 4/3  DB 4/3  DC 5/4  DD 5/4  DE 5/4  DF 5/4
        E0 4/4  E1 4/4  E2 4/4  E3 6/5  E4 4/4  E5 4/4  E6 4/4  E7 4/4
        E8 4/4  E9 4/4  EA 4/4  EB 4/4  EC 5/5  ED 5/5  EE 5/5  EF 5/5
        F0 5/4  F1 5/4  F2 5/4  F3 7/5  F4 5/4  F5 5/4  F6 5/4  F7 5/4
        F8 5/4  F9 5/4  FA 5/4  FB 5/4  FC 6/5  FD 6/5  FE 6/5  FF 6/5
        1021 5/5
        1030 4/4  1031 4/4  1032 4/4  1033 4/4  1034 4/4  1035 4/4  1036 4/4  1037 4/4
        1038 6/6  1039 6/6  103A 6/6  103B 6/6  103F 20/22
        1040 3/2  1043 3/2  1044 3/2  1046 3/2  1047 3/2  1048 3/2  1049 3/2  104A 3/2
        104C 3/2  104D 3/2  104F 3/2
        1053 3/2  1054 3/2  1056 3/2  1059 3/2  105A 3/2
        105C 3/2  105D 3/2  105F 3/2
        1080 5/4  1081 5/4  1082 5/4  1083 5/4  1084 5/4  1085 5/4  1086 4/4  1088 5/4
        1089 5/4  108A 5/4  108B 5/4  108C 5/4  108E 4/4
        1090 7/5  1091 7/5  1092 7/5  1093 7/5  1094 7/5  1095 7/5  1096 6/5  1097 6/5
        1098 7/5  1099 7/5  109A 7/5  109B 7/5  109C 7/5  109E 6/5  109F 6/5
        10A0 7/6  10A1 7/6  10A2 7/6  10A3 7/6  10A4 7/6  10A5 7/6  10A6 6/6  10A7 6/6
        10A8 7/6  10A9 7/6  10AA 7/6  10AB 7/6  10AC 7/6  10AE 6/6  10AF 6/6
        10B0 8/6  10B1 8/6  10B2 8/6  10B3 8/6  10B4 8/6  10B5 8/6  10B6 7/6  10B7 7/6
        10B8 8/6  10B9 8/6  10BA 8/6  10BB 8/6  10BC 8/6  10BE 7/6  10BF 7/6
        10CE 4/4
        10DC 8/7  10DD 8/7  10DE 6/5  10DF 6/5
        10EC 8/8  10ED 8/8  10EE 6/6  10EF 6/6
        10FC 9/8  10FD 9/8  10FE 7/6  10FF 7/6
        1130 7/6  1131 7/6  1132 7/6  1133 7/6  1134 7/6  1135 7/6  1136 7/6  1137 8/7
        113C 4/4  113D 5/5  113F 20/22
        1143 3/2  114A 3/2  114C 3/2  114D 3/2  114F 3/2
        1153 3/2  115A 3/2  115C 3/2  115D 3/2  115F 3/2
        1180 3/3  1181 3/3  1183 5/4  1186 3/3  118B 3/3  118C 5/4  118D 25/25  118E 34/34
        118F 28/28
        1190 5/4  1191 5/4  1193 7/5  1196 5/4  1197 5/4  119B 5/4  119C 7/5  119D 27/26
        119E 36/35  119F 30/29
        11A0 5/5  11A1 5/5  11A3 7/6  11A6 5/5  11A7 5/5  11AB 5/5  11AC 7/6  11AD 27/27
        11AE 36/36  11AF 30/30
        11B0 6/5  11B1 6/5  11B3 8/6  11B6 6/5  11B7 6/5  11BB 6/5  11BC 8/6  11BD 28/27
        11BE 37/36  11BF 31/30
        11C0 3/3  11C1 3/3  11C6 3/3  11CB 3/3
        11D0 5/4  11D1 5/4  11D6 5/4  11D7 5/4  11DB 5/4
        11E0 5/5  11E1 5/5  11E6 5/5  11E7 5/5  11EB 5/5
        11F0 6/5  11F1 6/5  11F6 6/5  11F7 6/5  11FB 6/5
        """;

    /// <summary>
    ///  Every instruction with one time takes the card's.
    /// </summary>
    /// <param name="native">Whether the processor runs in native mode.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void InstructionsTakeTheCardsCycles(bool native)
    {
        List<string> differences = [];
        string[] fields = Card.Split((char[])[' ', '\n', '\r'], StringSplitOptions.RemoveEmptyEntries);
        for (int index = 0; index < fields.Length; index += 2)
        {
            byte[] opcode = Convert.FromHexString(fields[index]);
            int expected = int.Parse(fields[index + 1].Split('/')[native ? 1 : 0], CultureInfo.InvariantCulture);
            int actual = Time(opcode, native);
            if (actual != expected) { differences.Add($"{fields[index]}: card {expected}, ours {actual}"); }
        }

        differences.Should().BeEmpty(string.Join('\n', differences));
    }

    /// <summary>
    ///  The instruction set's description gives every instruction the card's emulation mode time. Those left out
    ///  above take a time that their operands, a condition, the stacked flags or an interrupt decide.
    /// </summary>
    [TestMethod]
    public void TheDescriptionHasTheCardsCycles()
    {
        List<string> differences = [];
        InstructionSet set = HD6309Isa.InstructionSet;
        string[] fields = Card.Split((char[])[' ', '\n', '\r'], StringSplitOptions.RemoveEmptyEntries);
        HashSet<int> listed = [];
        for (int index = 0; index < fields.Length; index += 2)
        {
            byte[] bytes = [.. Convert.FromHexString(fields[index]), 0x84, 0, 0, 0];
            int expected = int.Parse(fields[index + 1].Split('/')[0], CultureInfo.InvariantCulture);
            if (!set.TryDecode(bytes, out int encoding))
            {
                differences.Add($"{fields[index]}: not described");
                continue;
            }

            listed.Add(encoding);
            int actual = set.GetEncoding(encoding).Cycles;
            if (actual != expected) { differences.Add($"{fields[index]}: card {expected}, description {actual}"); }
        }

        differences.Should().BeEmpty(string.Join('\n', differences));
        string[] others = [.. Enumerable.Range(0, set.Encodings.Count)
            .Where(encoding => !listed.Contains(encoding))
            .Select(encoding => set.MnemonicName(set.GetEncoding(encoding).Mnemonic))
            .Distinct()
            .Order(StringComparer.Ordinal)];

        others.Should().Equal(
            "CWAI", "LBCC", "LBCS", "LBEQ", "LBGE", "LBGT", "LBHI", "LBLE", "LBLS", "LBLT", "LBMI", "LBNE", "LBPL", "LBVC", "LBVS",
            "PSHS", "PSHU", "PULS", "PULU", "RTI", "SYNC", "TFM");
    }

    // Runs one instruction with operands that fit it as an immediate, as a direct or extended address in RAM and as the
    // postbyte ,X: positive, and small enough to divide.
    private static int Time(byte[] opcode, bool native)
    {
        M6809TestBus bus = new();
        int mode = opcode[^1] >> 4;
        bool indexed = mode is 0x3 or 0x6 or 0xA or 0xE;
        opcode.CopyTo(bus.Memory, index: 0x1000);
        bus.Memory.AsSpan(0x1000 + opcode.Length, length: 8).Fill(value: indexed ? (byte)0x84 : (byte)0x01);
        bus.Memory.AsSpan(0x0100, 0x200).Fill(value: 0x01);
        M6809Processor<M6809TestBus> cpu = new(bus, M6809Variant.HD6309);
        cpu.Registers = new()
        {
            PC = 0x1000,
            A = 0,
            B = 1,
            E = 1,
            F = 1,
            X = 0x0180,
            Y = 0x0180,
            U = 0x0180,
            S = 0x0180,
            DP = 1,
            CC = 0x50,
            MD = native ? (byte)1 : (byte)0
        };

        cpu.StepInstruction(1000);
        return (int)cpu.CycleCount;
    }
}
