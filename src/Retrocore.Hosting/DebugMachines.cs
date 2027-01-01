// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The machines a launch configuration's <c>machine</c> can name.
/// </summary>
internal static class DebugMachines
{
    /// <summary>
    ///  The Apple II family; the launch's <c>model</c> says which.
    /// </summary>
    internal const string Apple2 = "apple2";

    /// <summary>
    ///  The Apple IIe's name before the family shared one, which launches may still use for <see cref="Apple2"/>.
    /// </summary>
    internal const string Apple2e = "apple2e";

    /// <summary>
    ///  The TRS-80 Model I, with Level II or Level I BASIC.
    /// </summary>
    internal const string Trs80Model1 = "trs80-model1";

    /// <summary>
    ///  The TRS-80 Model III, 4 or 4P; the launch's <c>model</c> says which.
    /// </summary>
    internal const string Trs80Model3 = "trs80-model3";

    /// <summary>
    ///  The Model 4's own name, which launches may use for <see cref="Trs80Model3"/> with the Model 4 as its default.
    /// </summary>
    internal const string Trs80Model4 = "trs80-model4";

    /// <summary>
    ///  The TRS-80 Model II, 12 or 16; the launch's <c>model</c> says which.
    /// </summary>
    internal const string Trs80Model2 = "trs80-model2";

    /// <summary>
    ///  The Apple III.
    /// </summary>
    internal const string Apple3 = "apple3";

    /// <summary>
    ///  The Apple-1, with the Woz Monitor and the Apple Cassette Interface.
    /// </summary>
    internal const string Apple1 = "apple1";

    /// <summary>
    ///  The TRS-80 Color Computer 1, 2 or 3; the launch's <c>model</c> says which.
    /// </summary>
    internal const string Coco = "coco";

    /// <summary>
    ///  The Dragon, the Color Computer's relative from Dragon Data; the launch's <c>model</c> says which.
    /// </summary>
    internal const string Dragon = "dragon";

    /// <summary>
    ///  The Commodore PET 2001; the launch's <c>model</c> says which BASIC.
    /// </summary>
    internal const string Pet = "pet";

    /// <summary>
    ///  The Commodore VIC-20; the launch's <c>video</c> says NTSC or PAL.
    /// </summary>
    internal const string Vic20 = "vic20";

    /// <summary>
    ///  The Commodore 64; the launch's <c>video</c> says NTSC or PAL.
    /// </summary>
    internal const string C64 = "c64";

    /// <summary>
    ///  The Commodore 128.
    /// </summary>
    internal const string C128 = "c128";

    /// <summary>
    ///  The MITS Altair 8800.
    /// </summary>
    internal const string Altair = "altair";

    /// <summary>
    ///  The IMSAI 8080.
    /// </summary>
    internal const string Imsai = "imsai";

    /// <summary>
    ///  The Processor Technology Sol-20 or Sol-10; the launch's <c>model</c> says which.
    /// </summary>
    internal const string Sol = "sol";

    /// <summary>
    ///  The Ohio Scientific Model 400 Superboard, with a 6502 or a 6800; the launch's <c>model</c> says which.
    /// </summary>
    internal const string Osi400 = "osi400";

    /// <summary>
    ///  The BBC Micro, Model B or A; the launch's <c>model</c> says which.
    /// </summary>
    internal const string Bbc = "bbc";

    /// <summary>
    ///  The Kaypro II or 4, running CP/M; the launch's <c>model</c> says which.
    /// </summary>
    internal const string Kaypro2 = "kaypro2";

    /// <summary>
    ///  The TRS-80 Model 100 and Tandy 102.
    /// </summary>
    internal const string Trs80Model100 = "trs80-model100";

    /// <summary>
    ///  The Atari 800, 400, 1200XL, 600XL, 800XL, 65XE or 130XE; the launch's <c>model</c> says which.
    /// </summary>
    internal const string Atari = "atari800";

    /// <summary>
    ///  The Atari 520ST or 1040ST, with TOS in its ROM; the launch's <c>ramKilobytes</c> says how much memory it has.
    /// </summary>
    internal const string AtariSt = "atarist";

    /// <summary>
    ///  The Apple Lisa 2, with its 400K floppy drive (or Sun Remarketing's 800K one) and a ProFile.
    /// </summary>
    internal const string Lisa = "lisa";

    /// <summary>
    ///  The Macintosh 128K, with one 400K floppy drive or two.
    /// </summary>
    internal const string Mac128K = "mac128k";

    /// <summary>
    ///  The Macintosh 512K, the 128K with more memory, and by its <c>model</c> the 512K enhanced.
    /// </summary>
    internal const string Mac512K = "mac512k";

    /// <summary>
    ///  The Macintosh Plus, with 800K floppy drives and SCSI hard disks.
    /// </summary>
    internal const string MacPlus = "macplus";

    /// <summary>
    ///  The Macintosh SE, with one or two internal floppy drives, 800K or on the SE FDHD 1.4 MB, the Apple Desktop Bus
    ///  and SCSI hard disks; or as a model of it the Macintosh Classic.
    /// </summary>
    internal const string MacSE = "macse";

    /// <summary>
    ///  The ColecoVision, with a cartridge; the launch's <c>video</c> chooses NTSC or PAL.
    /// </summary>
    internal const string ColecoVision = "colecovision";

    /// <summary>
    ///  The Coleco Adam, with its keyboard and, from the launch, a cartridge.
    /// </summary>
    internal const string Adam = "adam";

    /// <summary>
    ///  The Xerox Alto, an Alto II or an Alto I, with its Diablo disk drives.
    /// </summary>
    internal const string Alto = "alto";

    /// <summary>
    ///  The TI-99/4A, with its keyboard.
    /// </summary>
    internal const string Ti99 = "ti99-4a";

    /// <summary>
    ///  An MSX; the launch's <c>model</c> says which, the Spectravideo SVI-728 or the Yamaha CX5M, whose
    ///  <c>video</c> chooses NTSC or PAL, the Philips NMS 8250 or the Panasonic FS-A1WX or FS-A1ST.
    /// </summary>
    internal const string Msx = "msx";

    /// <summary>
    ///  A Sinclair ZX Spectrum; the launch's <c>model</c> says which.
    /// </summary>
    internal const string Spectrum = "spectrum";

    /// <summary>
    ///  A Sinclair ZX81 or ZX80, or a Timex Sinclair 1000 or 1500; the launch's <c>model</c> says which.
    /// </summary>
    internal const string Zx81 = "zx81";

    /// <summary>
    ///  A Jupiter Ace.
    /// </summary>
    internal const string JupiterAce = "jupiterace";

    /// <summary>
    ///  An Amstrad CPC; the launch's <c>model</c> says which.
    /// </summary>
    internal const string Cpc = "cpc";

    /// <summary>
    ///  An IBM PC, the 5150, or with the launch's <c>model</c> <c>5160</c> a PC XT, with
    ///  <c>5170</c> a PC AT, or with <c>clone286</c> a clone of one.
    /// </summary>
    internal const string IbmPc = "ibmpc";

    /// <summary>
    ///  An IBM PCjr.
    /// </summary>
    internal const string Pcjr = "pcjr";

    /// <summary>
    ///  A Tandy 1000; the launch's <c>model</c> says which, the 1000 or the 1000 SX.
    /// </summary>
    internal const string Tandy1000 = "tandy1000";

    /// <summary>
    ///  The Apple IIgs; the launch's <c>model</c> says which ROM.
    /// </summary>
    internal const string Apple2gs = "apple2gs";

    /// <summary>
    ///  Gets the machine a launch names.
    /// </summary>
    /// <param name="machine">The launch's <c>machine</c> value.</param>
    /// <returns>The machine's identifier.</returns>
    /// <exception cref="ArgumentException">The value is missing or names no known machine.</exception>
    internal static string Require(string? machine) => machine switch
    {
        Apple2 or Apple2e => Apple2,
        Trs80Model1 => Trs80Model1,
        Trs80Model3 or Trs80Model4 => Trs80Model3,
        Trs80Model2 => Trs80Model2,
        Apple2gs => Apple2gs,
        Apple3 => Apple3,
        Apple1 => Apple1,
        Coco => Coco,
        Dragon => Dragon,
        Pet => Pet,
        Vic20 => Vic20,
        C64 => C64,
        C128 => C128,
        Altair => Altair,
        Imsai => Imsai,
        Sol => Sol,
        Osi400 => Osi400,
        Kaypro2 => Kaypro2,
        Trs80Model100 => Trs80Model100,
        Bbc => Bbc,
        Atari => Atari,
        AtariSt => AtariSt,
        Lisa => Lisa,
        Mac128K => Mac128K,
        Mac512K => Mac512K,
        MacPlus => MacPlus,
        MacSE => MacSE,
        ColecoVision => ColecoVision,
        Adam => Adam,
        Alto => Alto,
        Ti99 => Ti99,
        Msx => Msx,
        Spectrum => Spectrum,
        Zx81 => Zx81,
        JupiterAce => JupiterAce,
        Cpc => Cpc,
        IbmPc => IbmPc,
        Pcjr => Pcjr,
        Tandy1000 => Tandy1000,
        null => throw new ArgumentException($"machine is required, such as \"{Apple2}\", \"{Apple3}\", \"{Trs80Model1}\" or \"{Coco}\"."),
        _ => throw new ArgumentException(
            $"Unknown machine \"{machine}\"; the known machines are \"{Apple2}\", \"{Apple2gs}\", \"{Apple1}\", \"{Apple3}\", \"{Trs80Model1}\", "
                + $"\"{Trs80Model2}\", \"{Trs80Model3}\", \"{Trs80Model4}\", \"{Trs80Model100}\", \"{Coco}\", \"{Dragon}\", "
                + $"\"{Pet}\", \"{Vic20}\", \"{C64}\", \"{C128}\", \"{Altair}\", \"{Imsai}\", \"{Sol}\", \"{Osi400}\", \"{Kaypro2}\", \"{Bbc}\", "
                + $"\"{Atari}\", \"{AtariSt}\", \"{Lisa}\", \"{Mac128K}\", \"{Mac512K}\", \"{MacPlus}\", \"{MacSE}\", \"{ColecoVision}\", "
                + $"\"{Adam}\", \"{Alto}\", \"{Ti99}\", \"{Msx}\", \"{Spectrum}\", \"{Zx81}\", \"{JupiterAce}\", \"{Cpc}\", \"{IbmPc}\", "
                + $"\"{Pcjr}\" and \"{Tandy1000}\".")
    };
}
