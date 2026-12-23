// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

// The Dragon's BASIC, for the BASIC thread and the program document. It is the Color Computer's Color and Extended
// Color BASIC assembled as one, with the same direct page, stack and statement loop, so CocoDebugTarget.Basic.cs reads
// it. Its routines are named here by where the ROM has them, which is the same in every Dragon's, so the thread works
// without DragonBasic.asm, which has the names. A Dragon 64's second ROM is the same code for $C000, which its 64K mode copies into the RAM there.
internal sealed partial class CocoDebugTarget
{
    // The routines, by their offsets in the 16 KB ROM, which the mask leaves of an address.
    private const int DragonRomMask = 0x3FFF;
    private const int DragonError = 0x0344;
    private const int DragonPrompt = 0x0371;
    private const int DragonStatement = 0x04DC;
    private const int DragonEnd = 0x0532;
    private const int DragonStop = 0x0539;
    private const int DragonEndProgram = 0x0545;
    private const int DragonContinue = 0x0560;
    private const int DragonRun = 0x05A5;

    private const ushort DragonLowRom = 0x8000;
    private const ushort DragonHighRom = 0xC000;

    // Where BASIC keeps its command table's address, in the ROM it runs from.
    private const ushort CommandTable = 0x0123;

    // The second of the two hooks the error routine calls first: an RTS, or DragonDOS's jump to its own error routine,
    // which its commands' errors enter directly.
    private const ushort ErrorHook = 0x0191;
    private const byte JumpExtended = 0x7E;

    // DragonDOS's ERROR GOTO: negative when an error goes to its line.
    private const ushort ErrorGotoFlag = 0x0614;

    // The errors' two letters, by code / 2, and DragonDOS's, from 128.
    private static readonly string[] s_dragonErrors =
    [
        "NF", "SN", "RG", "OD", "FC", "OV", "OM", "UL", "BS", "DD", "/0", "ID", "TM", "OS", "LS", "ST", "CN", "UF",
        "FD", "AO", "DN", "IO", "FM", "NO", "IE", "DS", "NE"
    ];

    private static readonly string[] s_dragonDosErrors =
    [
        "NR", "SK", "WP", "RT", "RF", "CC", "LD", "BT", "IV", "FD", "DF", "FS", "PT", "PE", "FF", "FE", "NE", "TF",
        "PR", "??"
    ];

    // The statement routine's start: BEQ to an RTS, a JSR to its hook at $0179, and TSTA.
    private static ReadOnlySpan<byte> DragonStatementCode => [0x27, 0x3C, 0xBD, 0x01, 0x79, 0x4D];

    // DragonDOS's error routine tests ERROR GOTO's flag: TST $0614 and BPL.
    private static ReadOnlySpan<byte> ErrorGotoTest => [0x7D, 0x06, 0x14, 0x2A];

    // The first of DragonDOS's words, as its ROM holds them, each with its last letter's high bit set.
    private static readonly byte[] s_dragonDosWords =
        [.. "AUT"u8, 0xCF, .. "BACKU"u8, 0xD0, .. "BEE"u8, 0xD0, .. "BOO"u8, 0xD4];

    private BasicRom? _dragonBasicRom;

    // The BASIC ROM the machine runs now, by the command table's address, or none when its code is not in memory.
    private int DragonBasicOrigin
    {
        get
        {
            ushort origin = Word(CommandTable) >= DragonHighRom ? DragonHighRom : DragonLowRom;
            return Holds((ushort)(origin + DragonStatement), DragonStatementCode) ? origin : -1;
        }
    }

    // An error is seen where DragonDOS's routine starts when it is fitted, as its own commands' errors go straight there
    // and BASIC's come by the hook.
    private BasicRom? DragonBasicRom
    {
        get
        {
            int origin = DragonBasicOrigin;
            if (origin < 0) { return null; }
            ushort At(int offset) => (ushort)(origin + offset);
            ushort error = Peek(ErrorHook) == JumpExtended ? (ushort)Word(ErrorHook + 1) : At(DragonError);
            if (_dragonBasicRom is { } known && known.Gone == At(DragonStatement) && known.Error == error)
            {
                return known;
            }

            return _dragonBasicRom = new(
                StatementStart: At(DragonStatement),
                Gone: At(DragonStatement),
                Prompt: At(DragonPrompt),
                Error: error,
                Run: At(DragonRun),
                Continue: At(DragonContinue),
                Stops: new Dictionary<ushort, string>
                {
                    [At(DragonStop)] = BasicRom.StopOrBreak,
                    [At(DragonEnd)] = "END",
                    [At(DragonEndProgram)] = "PRGEND"
                });
        }
    }

    // Whether the DOS in the cartridge port adds DragonDOS's words, as SuperDOS does and another DOS may not. In the 64K
    // mode BASIC's RAM is in the cartridge's place, so there is no DOS.
    private bool HasDragonDosWords =>
        _machine.Bus.DiskController is { } controller
            && DragonBasicOrigin != DragonHighRom
            && controller.Rom.Bytes.IndexOf(s_dragonDosWords) >= 0;

    // Whether a DOS with DragonDOS's ERROR GOTO handles BASIC's errors.
    private bool HasErrorGoto
    {
        get
        {
            if (!Dragon || DragonBasicOrigin != DragonLowRom || Peek(ErrorHook) != JumpExtended) { return false; }
            ushort routine = (ushort)Word(ErrorHook + 1);
            for (int offset = 0; offset < 0x40; offset++)
            {
                if (Holds((ushort)(routine + offset), ErrorGotoTest)) { return true; }
            }

            return false;
        }
    }

    // The error whose code is in B: DragonDOS's go from 128. With ERROR GOTO on and a program running, DragonDOS goes on
    // at its line.
    private (int Code, string Message, bool Handled) DragonBasicError(int code)
    {
        string[] errors = code < 128 ? s_dragonErrors : s_dragonDosErrors;
        int index = (code & 0x7F) / 2;
        string message = index < errors.Length ? $"?{errors[index]} ERROR" : $"error {code}";
        bool handled = Word(CurrentLine) != 0xFFFF && HasErrorGoto && Peek(ErrorGotoFlag) >= 0x80;
        return (code, message, handled);
    }

    private bool Holds(ushort address, ReadOnlySpan<byte> bytes)
    {
        for (int i = 0; i < bytes.Length; i++)
        {
            if (Peek((ushort)(address + i)) != bytes[i]) { return false; }
        }

        return true;
    }
}
