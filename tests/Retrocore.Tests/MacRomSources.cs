// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Macintosh;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's sources of the Macintoshes' ROMs, by the machine's id: <c>mac512k</c>, <c>macplus</c>, <c>macse</c>,
///  <c>macsefdhd</c> or <c>macclassic</c>.
/// </summary>
internal static class MacRomSources
{
    private static readonly Dictionary<string, Lazy<AssemblyResult>> s_assembled = new()
    {
        ["mac512k"] = new(() => MacDebugTarget.AssembleRom64K(PathOf("Rom64K.asm"), model: 512)),
        ["macplus"] = new(() => MacDebugTarget.AssemblePlusRom(PathOf("PlusRom.asm"))),
        ["macse"] = new(() => MacDebugTarget.AssembleSeRom(PathOf("SeRom.asm"), MacModel.MacSE)),
        ["macsefdhd"] = new(() => MacDebugTarget.AssembleSeRom(PathOf("SeRom.asm"), MacModel.MacSEFdhd)),
        ["macclassic"] = new(() => MacDebugTarget.AssembleSeRom(PathOf("SeRom.asm"), MacModel.MacClassic))
    };

    /// <summary>
    ///  Gets a source's path in the SDK's folder.
    /// </summary>
    /// <param name="file">The file's name.</param>
    /// <returns>The path.</returns>
    public static string PathOf(string file) =>
        Path.GetFullPath(Path.Join(AppContext.BaseDirectory, "Sdk", "Roms", "Macintosh", file));

    /// <summary>
    ///  Gets the machine's model.
    /// </summary>
    /// <param name="id">The machine.</param>
    /// <returns>The model.</returns>
    public static MacModel Model(string id) => id switch
    {
        "mac512k" => MacModel.Mac512K,
        "macplus" => MacModel.MacPlus,
        "macse" => MacModel.MacSE,
        "macsefdhd" => MacModel.MacSEFdhd,
        "macclassic" => MacModel.MacClassic,
        _ => throw new ArgumentOutOfRangeException(nameof(id), id, message: null)
    };

    /// <summary>
    ///  Gets the assembly of a machine's ROM.
    /// </summary>
    /// <param name="id">The machine.</param>
    /// <returns>The result.</returns>
    public static AssemblyResult Assembled(string id) => s_assembled[id].Value;

    /// <summary>
    ///  Gets the routines of modules, not the entries inside of them, whose documentation has a <c>Keeps:</c> section.
    /// </summary>
    /// <param name="id">The machine.</param>
    /// <param name="modules">The modules' names.</param>
    /// <returns>The routines' names.</returns>
    public static IEnumerable<string> Routines(string id, params ReadOnlySpan<string> modules) =>
        Entries(id, modules).Where(name => !name.Contains(':'));

    /// <summary>
    ///  Gets the routines of modules, and the entries inside of them, whose documentation has a <c>Keeps:</c> section and
    ///  which the machine's ROM has.
    /// </summary>
    /// <param name="id">The machine.</param>
    /// <param name="modules">
    ///  The modules' names. The Macintosh SE's own module is taken where it has one, and else the Macintosh Plus's.
    /// </param>
    /// <returns>Their names, with the routine's before an entry's.</returns>
    public static List<string> Entries(string id, params ReadOnlySpan<string> modules)
    {
        IReadOnlyDictionary<string, long> symbols = Assembled(id).Symbols;
        List<string> names = [];
        foreach (string module in modules)
        {
            string path = PathOf($"SeRom.{module}.asm");
            if (id == "mac512k") { path = PathOf($"Rom64K.{module}.asm"); }
            else if (id == "macplus" || !File.Exists(path)) { path = PathOf($"PlusRom.{module}.asm"); }
            names.AddRange(Documented(path).Where(symbols.ContainsKey));
        }

        // A routine that differs between two ROMs is in a shared module twice.
        return [.. names.Distinct()];
    }

    private static IEnumerable<string> Documented(string path)
    {
        bool keeps = false;
        string routine = "";
        foreach (string text in File.ReadLines(path))
        {
            string line = text.Trim();
            if (line.StartsWith(";; Keeps:", StringComparison.Ordinal))
            {
                keeps = true;
            }
            else if (line == ".endproc")
            {
                routine = "";
            }
            else if (line.StartsWith(".proc ", StringComparison.Ordinal))
            {
                routine = line[6..];
                if (keeps) { yield return routine; }
                keeps = false;
            }
            else if (line.EndsWith(':') && line[0] != ';')
            {
                // Some routines go on into the next one, and are only a label.
                if (keeps) { yield return routine.Length == 0 ? line[..^1] : $"{routine}::{line[..^1]}"; }
                keeps = false;
            }
        }
    }
}
