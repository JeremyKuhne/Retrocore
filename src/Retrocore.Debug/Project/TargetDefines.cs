// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Project;

namespace Retrocore.Debug.Project;

/// <summary>
///  What every build of a target is given besides its sources: the SDK's <c>RC_</c> defines, and the folders its
///  <c>&lt;cpu.inc&gt;</c>, <c>&lt;machine.inc&gt;</c> and <c>&lt;environment.inc&gt;</c> come from.
/// </summary>
/// <remarks>
///  <para>
///   The build, the <c>project</c> launch and the language server all take a target's symbols and SDK paths from
///   here, so a source chooses the same code in each.
///  </para>
///  <para>
///   The defines are <c>RC_SDK</c>, the SDK's major version; <c>RC_CPU_&lt;cpu&gt;</c>, 1 for the target's CPU and
///   every CPU whose code it runs (<c>RC_CPU_6502</c> and <c>RC_CPU_65C02</c> for a <c>65c02</c> target);
///   <c>RC_MACHINE_&lt;family&gt;</c>, 1 for the machine's family (<c>RC_MACHINE_APPLE2</c>);
///   <c>RC_MODEL_&lt;machine&gt;</c>, 1 for the exact machine by its catalog id (<c>RC_MODEL_APPLE2_IIE_ENHANCED</c>,
///   <c>RC_MODEL_PET4032</c>); <c>RC_ENV_&lt;environment&gt;</c>, 1 for the environment (<c>RC_ENV_BARE</c>);
///   <c>RC_RAM_KB</c>, the machine's RAM, its <c>ramKilobytes</c> option or the launch's default, but on the VIC-20
///   and the TI-99/4A by their expansion's option (<see cref="RamKilobytes"/>);
///   <c>RC_SCREEN_COLUMNS</c> and <c>RC_SCREEN_ROWS</c>, the text screen the machine's ROM starts in; and
///   <c>RC_TARGET</c>, the target's name, as a textual definition of a quoted string.
///  </para>
///  <para>
///   In each name, a catalog id's, family's, CPU's or environment's letters are capitals, and its <c>-</c> and
///   <c>.</c> are <c>_</c>.
///  </para>
/// </remarks>
internal static class TargetDefines
{
    /// <summary>
    ///  The prefix of the SDK's names, which a project may not define.
    /// </summary>
    internal const string Prefix = "RC_";

    /// <summary>
    ///  The textual definition of the target's name.
    /// </summary>
    internal const string TargetName = "RC_TARGET";

    /// <summary>
    ///  Gets the SDK's defines for a target.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>Each define's value.</returns>
    internal static Dictionary<string, long> Symbols(ProjectTarget target)
    {
        Dictionary<string, long> symbols = new(StringComparer.Ordinal)
        {
            ["RC_SDK"] = int.TryParse(target.Project.Sdk, out int major) ? major : 0
        };

        foreach (ProjectCpu cpu in ProjectCpu.All.Where(target.Cpu.Runs))
        {
            symbols[$"RC_CPU_{Part(cpu.Name)}"] = 1;
        }

        symbols[$"RC_MACHINE_{Part(target.Machine.Family)}"] = 1;
        symbols[$"RC_MODEL_{Part(target.Machine.Id)}"] = 1;
        symbols[$"RC_ENV_{Part(target.Environment)}"] = 1;
        symbols["RC_RAM_KB"] = RamKilobytes(target);
        symbols["RC_SCREEN_COLUMNS"] = target.Machine.Columns;
        symbols["RC_SCREEN_ROWS"] = target.Machine.Rows;
        return symbols;
    }

    /// <summary>
    ///  Gets the SDK's textual definitions for a target: <c>RC_TARGET</c>, its name as a quoted string.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>Each definition's text.</returns>
    internal static Dictionary<string, string> Texts(ProjectTarget target) =>
        new(StringComparer.Ordinal) { [TargetName] = $"\"{target.Name}\"" };

    /// <summary>
    ///  Gets the folders angle-bracket includes search for a target, in order: the machine's own header folder, its
    ///  family's, the environment's, the CPU's and its family's, then the SDK version's root and the SDK's root.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <param name="sdk">The SDK's root, the host's <c>Sdk/</c> folder.</param>
    /// <returns>The folders that exist, and the two roots.</returns>
    /// <remarks>
    ///  <para>
    ///   So <c>.include &lt;machine.inc&gt;</c> finds the machine's header, and a model's header reaches its
    ///   family's as <c>&lt;machines/&lt;family&gt;/machine.inc&gt;</c> through the version's root.
    ///  </para>
    /// </remarks>
    internal static List<string> SdkPaths(ProjectTarget target, string sdk)
    {
        string version = Path.Join(sdk, target.Project.Sdk);
        List<string> folders =
        [
            Path.Join(version, "machines", target.Machine.Id),
            Path.Join(version, "machines", target.Machine.Family),
            Path.Join(version, "environments", target.Environment),
            Path.Join(version, "cpus", target.Cpu.Name),
            Path.Join(version, "cpus", CpuFamily(target.Cpu).Name)
        ];

        return [.. folders.Distinct(StringComparer.Ordinal).Where(Directory.Exists), version, sdk];
    }

    /// <summary>
    ///  Gets the target marker needed to browse a stock SDK header outside a build.
    /// </summary>
    /// <param name="path">The full path to check.</param>
    /// <param name="sdk">The SDK directory.</param>
    /// <returns>The marker, or null if the path does not name a target-specific header in this SDK.</returns>
    internal static string? HeaderMarker(string path, string sdk)
    {
        string[] parts = Path.GetRelativePath(sdk, path).Split(Path.DirectorySeparatorChar);
        if (parts.Length != 4 || !RetrocoreProject.SdkVersions.Contains(parts[0], StringComparer.Ordinal))
        {
            return null;
        }

        StringComparison comparison = LaunchMedia.PathComparison;
        string id = Part(parts[2]);
        if (string.Equals(parts[1], "cpus", comparison) && string.Equals(parts[3], "cpu.inc", comparison))
        {
            return $"RC_CPU_{id}";
        }

        if (string.Equals(parts[1], "machines", comparison) && string.Equals(parts[3], "machine.inc", comparison))
        {
            // The TRS-80 header requires a Level II ROM model, not just the machine family.
            return id == "TRS80" ? "RC_MODEL_TRS80_MODEL1_LEVEL2" : $"RC_MACHINE_{id}";
        }

        return string.Equals(parts[1], "environments", comparison) && string.Equals(parts[3], "environment.inc", comparison)
            ? $"RC_ENV_{id}" : null;
    }

    /// <summary>
    ///  Gets a name as it appears in a define: capitals, with <c>-</c> and <c>.</c> as <c>_</c>.
    /// </summary>
    /// <param name="name">The name, such as <c>apple2-iie-enhanced</c>.</param>
    /// <returns>The define's part, such as <c>APPLE2_IIE_ENHANCED</c>.</returns>
    internal static string Part(string name) => name.ToUpperInvariant().Replace('-', '_').Replace('.', '_');

    /// <summary>
    ///  Gets the target's RAM in kilobytes, as <c>RC_RAM_KB</c> gives it.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The RAM.</returns>
    // The target's RAM: its ramKilobytes, or the machine's default. The Model I's default follows its Expansion
    // Interface, which a Level II machine has unless its target says not and a Level I one only when it says so:
    // 48K with it, otherwise 16K under Level II and 4K under Level I, as the launch has it. The VIC-20's follows its
    // ramExpansion, and the TI-99/4A's its memoryExpansion, which its pcodeCard brings.
    internal static int RamKilobytes(ProjectTarget target)
    {
        // The VIC-20's RAM is its 5K and the expansion's, whatever ramKilobytes says, which its launch does not read; an
        // expansion it does not know is the launch's to refuse.
        if (target.Machine.Machine == "vic20")
        {
            string? expansion = target.Options["ramExpansion"]?.GetValueKind() == System.Text.Json.JsonValueKind.String
                ? target.Options["ramExpansion"]?.GetValue<string>()
                : null;

            return expansion switch
            {
                "3k" => 8,
                "8k" => 13,
                "16k" => 21,
                "24k" => 29,
                "32k" => 32,
                _ => 5
            };
        }

        // The TI-99/4A's RAM is the 32K an expansion of any size shows at once when it has one, else the scratchpad;
        // its launch does not read ramKilobytes.
        if (target.Machine.Machine == "ti99-4a")
        {
            try
            {
                if (Ti99DebugTarget.MemoryExpansion(target.Options, out _) ?? target.Options.Bool("pcodeCard") ?? false)
                {
                    return 32;
                }
            }
            catch (ArgumentException)
            {
                // The launch refuses it.
            }

            return target.Machine.RamKilobytes;
        }

        // Read as the launch reads it. One that is not a whole number leaves the define the default; a size the
        // machine does not offer is the define's value as given, and the launch refuses it.
        try
        {
            if (target.Options.Int("ramKilobytes") is { } kilobytes) { return kilobytes; }
        }
        catch (ArgumentException)
        {
            // The launch refuses it.
        }

        if (target.Machine.Machine == "trs80-model1")
        {
            bool level1 = target.Machine.Rom == "level1";
            bool expansion = target.Options["expansionInterface"]?.GetValueKind() switch
            {
                System.Text.Json.JsonValueKind.True => true,
                System.Text.Json.JsonValueKind.False => false,
                _ => !level1
            };

            return expansion ? 48 : level1 ? 4 : 16;
        }

        return target.Machine.RamKilobytes;
    }

    // The CPU whose folder holds the family's shared header: the NMOS 6502 for every 65C02 and the 65C816, the 6809
    // for the 6309, the Z80 for the R800, the 8080 for the 8085.
    private static ProjectCpu CpuFamily(ProjectCpu cpu)
    {
        if (cpu.Runs(ProjectCpu.Mos6502)) { return ProjectCpu.Mos6502; }
        if (cpu.Runs(ProjectCpu.M6809)) { return ProjectCpu.M6809; }
        if (cpu.Runs(ProjectCpu.Z80)) { return ProjectCpu.Z80; }
        return cpu.Runs(ProjectCpu.I8080) ? ProjectCpu.I8080 : cpu;
    }
}
