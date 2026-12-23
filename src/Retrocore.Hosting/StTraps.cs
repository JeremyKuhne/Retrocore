// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Frozen;

namespace Retrocore.Hosting;

/// <summary>
///  TOS's calls on the Atari ST: GEMDOS with <c>TRAP #1</c>, GEM's AES and VDI with <c>TRAP #2</c>, the BIOS with
///  <c>TRAP #13</c>, the XBIOS with <c>TRAP #14</c>, and Line-A's drawing with the words <c>$A000</c> to <c>$A00F</c>,
///  which the 68000 has no instruction for.
/// </summary>
/// <remarks>
///  <para>
///   A call to GEMDOS, the BIOS or the XBIOS has its function's number, a word, on the top of the stack, with the
///   parameters above it. A call to GEM has <c>$C8</c> for the AES or <c>$73</c> for the VDI in D0's low word, and in
///   D1 the address of a block of addresses, the first of which is the control array's, a list of words that starts
///   with the function's opcode.
///  </para>
///  <para>
///   Two of the VDI's opcodes, <c>$05</c> for escapes and <c>$0B</c> for the general drawing primitives, each serve
///   several functions, which an identifier in the control array's sixth word tells apart. Those functions are
///   numbered here by that identifier times 256 and the opcode, so <c>v_bar</c> is <c>$010B</c>.
///  </para>
///  <para>
///   The names are those of Atari's <em>GEMDOS Reference Manual</em> (1990), <em>A Hitchhiker's Guide to the
///   BIOS</em> (1990), written as C programs write them, the <em>Blitter User's Manual</em> (1987) for
///   <c>Blitmode</c>, the <em>Rainbow TOS Release Notes</em> (1991) for <c>Floprate</c>, the two volumes of the
///   <em>GEM Programmer's Guide</em> (1989) and the <em>S.A.L.A.D.</em> (1987) for Line-A. <c>fsel_exinput</c> and
///   <c>wind_new</c>, which came with TOS 1.04, are from <em>The Atari Compendium</em> (1992).
///  </para>
/// </remarks>
internal static partial class StTraps
{
    private const ushort GemDosTrap = 0x4E41;
    private const ushort GemTrap = 0x4E42;
    private const ushort BiosTrap = 0x4E4D;
    private const ushort XbiosTrap = 0x4E4E;
    private const ushort AesMagic = 0xC8;

    // MOVE.W #n,-(SP), MOVE.L #n,-(SP) and CLR.W -(SP), and the bytes that MOVE.L takes.
    private const ushort PushWord = 0x3F3C;
    private const ushort PushLong = 0x2F3C;
    private const ushort PushZero = 0x4267;
    private const uint LongPushSize = 6;

    private const ushort VdiMagic = 0x73;
    private const int EscapeOpcode = 0x05;
    private const int PrimitiveOpcode = 0x0B;

    // The control array's word with an escape's or a primitive's identifier.
    private const uint Identifier = 5;

    /// <summary>
    ///  Gets GEMDOS's calls, as breakpoints and log messages name them.
    /// </summary>
    public static SystemCallSet GemDos { get; } = new(
        "gemdos",
        "GEMDOS",
        "Fopen or $3D",
        digits: 2,
        takesAnyNumber: true,
        ReadNames("""
            00 Pterm0 Cconin Cconout Cauxin Cauxout Cprnout Crawio Crawcin Cnecin Cconws Cconrs Cconis
            0E Dsetdrv
            10 Cconos Cprnos Cauxis Cauxos
            19 Dgetdrv Fsetdta
            20 Super
            2A Tgetdate Tsetdate Tgettime Tsettime
            2F Fgetdta Sversion Ptermres
            36 Dfree
            39 Dcreate Ddelete Dsetpath Fcreate Fopen Fclose Fread Fwrite Fdelete Fseek Fattrib
            45 Fdup Fforce Dgetpath Malloc Mfree Mshrink Pexec Pterm
            4E Fsfirst Fsnext
            56 Frename Fdatime
            """));

    /// <summary>
    ///  Gets the BIOS's calls, as breakpoints and log messages name them.
    /// </summary>
    public static SystemCallSet Bios { get; } = new(
        "bios",
        "BIOS",
        "Bconout or $03",
        digits: 2,
        takesAnyNumber: true,
        ReadNames("""
            00 Getmpb Bconstat Bconin Bconout Rwabs Setexc Tickcal Getbpb Bcostat Mediach Drvmap Kbshift
            """));

    /// <summary>
    ///  Gets the XBIOS's calls, as breakpoints and log messages name them.
    /// </summary>
    public static SystemCallSet Xbios { get; } = new(
        "xbios",
        "XBIOS",
        "Setscreen or $05",
        digits: 2,
        takesAnyNumber: true,
        ReadNames("""
            00 Initmous Ssbrk Physbase Logbase Getrez Setscreen Setpalette Setcolor Floprd Flopwr Flopfmt
            0C Midiws Mfpint Iorec Rsconf Keytbl Random Protobt Flopver Scrdmp Cursconf Settime Gettime
            18 Bioskeys Ikbdws Jdisint Jenabint Giaccess Offgibit Ongibit Xbtimer Dosound Setprt Kbdvbase Kbrate
            24 Prtblk Vsync Supexec Puntaes
            29 Floprate
            40 Blitmode
            """));

    /// <summary>
    ///  Gets the AES's calls, as breakpoints and log messages name them.
    /// </summary>
    public static SystemCallSet Aes { get; } = new(
        "aes",
        "AES",
        "form_alert or $34",
        digits: 2,
        takesAnyNumber: true,
        ReadNames("""
            0A appl_init appl_read appl_write appl_find appl_tplay appl_trecord
            13 appl_exit evnt_keybd evnt_button evnt_mouse evnt_mesag evnt_timer evnt_multi evnt_dclick
            1E menu_bar menu_icheck menu_ienable menu_tnormal menu_text menu_register
            28 objc_add objc_delete objc_draw objc_find objc_offset objc_order objc_edit objc_change
            32 form_do form_dial form_alert form_error form_center form_keybd form_button
            46 graf_rubberbox graf_dragbox graf_movebox graf_growbox graf_shrinkbox graf_watchbox graf_slidebox
            4D graf_handle graf_mouse graf_mkstate scrp_read scrp_write
            5A fsel_input fsel_exinput
            64 wind_create wind_open wind_close wind_delete wind_get wind_set wind_find wind_update wind_calc wind_new
            6E rsrc_load rsrc_free rsrc_gaddr rsrc_saddr rsrc_obfix
            78 shel_read shel_write shel_get shel_put shel_find shel_envrn
            """));

    /// <summary>
    ///  Gets the VDI's calls, as breakpoints and log messages name them.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Each of the four input functions has two names, for waiting and for not, and one opcode: <c>vsin_mode</c> says
    ///   which it does. The one that waits is shown, and either can be asked for.
    ///  </para>
    /// </remarks>
    public static SystemCallSet Vdi { get; } = new(
        "vdi",
        "VDI",
        "v_pline or $06",
        digits: 4,
        takesAnyNumber: true,
        ReadNames(
            """
            01 v_opnwk v_clswk v_clrwk v_updwk
            06 v_pline v_pmarker v_gtext v_fillarea v_cellarray
            0C vst_height vst_rotation vs_color vsl_type vsl_width vsl_color vsm_type vsm_height vsm_color
            15 vst_font vst_color vsf_interior vsf_style vsf_color vq_color vq_cellarray
            1C vrq_locator vrq_valuator vrq_choice vrq_string vswr_mode vsin_mode
            23 vql_attributes vqm_attributes vqf_attributes vqt_attributes vst_alignment
            64 v_opnvwk v_clsvwk vq_extnd v_contourfill vsf_perimeter v_get_pixel vst_effects vst_point vsl_ends
            6D vro_cpyfm vr_trnfm vsc_form vsf_udpat vsl_udsty vr_recfl vqin_mode vqt_extent vqt_width vex_timv
            77 vst_load_fonts vst_unload_fonts vrt_cpyfm v_show_c v_hide_c vq_mouse vex_butv vex_motv vex_curv
            80 vq_key_s vs_clip vqt_name vqt_fontinfo
            """,
            """
            01 vq_chcells v_exit_cur v_enter_cur v_curup v_curdown v_curright v_curleft v_curhome v_eeos v_eeol
            0B vs_curaddress v_curtext v_rvon v_rvoff vq_curaddress vq_tabstatus v_hardcopy v_dspcur v_rmcur
            14 v_form_adv v_output_window v_clear_disp_list v_bit_image
            3C vs_palette
            5B vqp_films vqp_state vsp_state vsp_save vsp_message vqp_error
            62 v_meta_extents v_write_meta vm_filename
            """,
            """
            01 v_bar v_arc v_pieslice v_circle v_ellipse v_ellarc v_ellpie v_rbox v_rfbox v_justified
            """),
        otherNames: new Dictionary<string, int>
        {
            ["vsm_locator"] = 0x1C,
            ["vsm_valuator"] = 0x1D,
            ["vsm_choice"] = 0x1E,
            ["vsm_string"] = 0x1F
        });

    /// <summary>
    ///  Gets Line-A's calls, as breakpoints and log messages name them.
    /// </summary>
    public static SystemCallSet LineA { get; } = new(
        "linea",
        "Line-A",
        "Show Mouse or $A009",
        digits: 4,
        takesAnyNumber: false,
        new Dictionary<int, string>
        {
            [0xA000] = "Initialization",
            [0xA001] = "Put Pixel",
            [0xA002] = "Get Pixel",
            [0xA003] = "Arbitrary Line",
            [0xA004] = "Horizontal Line",
            [0xA005] = "Filled Rectangle",
            [0xA006] = "Filled Polygon",
            [0xA007] = "BitBlt",
            [0xA008] = "TextBlt",
            [0xA009] = "Show Mouse",
            [0xA00A] = "Hide Mouse",
            [0xA00B] = "Transform Mouse",
            [0xA00C] = "Undraw Sprite",
            [0xA00D] = "Draw Sprite",
            [0xA00E] = "Copy Raster",
            [0xA00F] = "Seedfill"
        }.ToFrozenDictionary());

    /// <summary>
    ///  Gets every set, in the order a program's calls go down from GEM to the hardware.
    /// </summary>
    public static IReadOnlyList<SystemCallSet> Sets { get; } = [Aes, Vdi, GemDos, Bios, Xbios, LineA];

    /// <summary>
    ///  Finds the call an instruction makes.
    /// </summary>
    /// <param name="word">The instruction's word.</param>
    /// <param name="stack">The stack pointer.</param>
    /// <param name="d0">Register D0.</param>
    /// <param name="d1">Register D1.</param>
    /// <param name="peek">Reads a byte of the program's memory.</param>
    /// <returns>The call, or null when it makes none of TOS's.</returns>
    public static SystemCall? Find(ushort word, uint stack, uint d0, uint d1, Func<uint, byte> peek)
    {
        return word switch
        {
            GemDosTrap => new(GemDos, WordAt(peek, stack)),
            BiosTrap => new(Bios, WordAt(peek, stack)),
            XbiosTrap => new(Xbios, WordAt(peek, stack)),
            GemTrap when (ushort)d0 == AesMagic => new(Aes, WordAt(peek, LongAt(peek, d1))),
            GemTrap when (ushort)d0 == VdiMagic => new(Vdi, VdiNumber(LongAt(peek, d1))),
            _ when LineA.Name(word) is not null => new(LineA, word),
            _ => null
        };

        int VdiNumber(uint control)
        {
            int opcode = WordAt(peek, control);
            return opcode is EscapeOpcode or PrimitiveOpcode
                ? ((WordAt(peek, control + (2 * Identifier)) & 0xFF) << 8) | opcode
                : opcode;
        }
    }

    /// <summary>
    ///  Names the call to GEMDOS, the BIOS or the XBIOS that a <c>TRAP</c> makes, from the instruction before it, which
    ///  puts the function's number on the stack: <c>MOVE.W #n,-(SP)</c>, <c>CLR.W -(SP)</c> for 0, or a
    ///  <c>MOVE.L #n,-(SP)</c>, whose high word is the number and whose low word is the first parameter.
    /// </summary>
    /// <param name="address">The instruction's address.</param>
    /// <param name="peek">Reads a byte of the code.</param>
    /// <returns>
    ///  The name, or null when it is no such trap, its number has no name, or another instruction is before it.
    /// </returns>
    public static string? NameAt(uint address, Func<uint, byte> peek)
    {
        SystemCallSet? set = WordAt(peek, address) switch
        {
            GemDosTrap => GemDos,
            BiosTrap => Bios,
            XbiosTrap => Xbios,
            _ => null
        };

        if (set is null || address < LongPushSize) { return null; }
        if (WordAt(peek, address - 4) == PushWord) { return set.Name(WordAt(peek, address - 2)); }
        if (WordAt(peek, address - LongPushSize) == PushLong) { return set.Name(WordAt(peek, address - 4)); }
        return WordAt(peek, address - 2) == PushZero ? set.Name(0) : null;
    }

    private static ushort WordAt(Func<uint, byte> peek, uint address) =>
        (ushort)((peek(address & M68000Frames.AddressMask) << 8) | peek((address + 1) & M68000Frames.AddressMask));

    private static uint LongAt(Func<uint, byte> peek, uint address) =>
        ((uint)WordAt(peek, address) << 16) | WordAt(peek, address + 2);

    // Reads a table's rows: a number, then the names from it on. The escapes' and primitives' numbers are identifiers.
    private static FrozenDictionary<int, string> ReadNames(string table, string escapes = "", string primitives = "")
    {
        Dictionary<int, string> names = [];
        Add(table, number => number);
        Add(escapes, number => (number << 8) | EscapeOpcode);
        Add(primitives, number => (number << 8) | PrimitiveOpcode);
        return names.ToFrozenDictionary();

        void Add(string rows, Func<int, int> numbered)
        {
            foreach (string row in rows.Split('\n', StringSplitOptions.TrimEntries))
            {
                if (row.Length == 0) { continue; }
                string[] words = row.Split(' ');
                int number = Convert.ToInt32(words[0], 16);
                foreach (string name in words.AsSpan(1)) { names.Add(numbered(number++), name); }
            }
        }
    }
}
