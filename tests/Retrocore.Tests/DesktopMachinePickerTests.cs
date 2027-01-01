// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Catalog;
using Retrocore.Desktop;
using System.Text.RegularExpressions;

namespace Retrocore.Tests;

/// <summary>
///  The machine picker's rows and its search.
/// </summary>
[TestClass]
public sealed partial class DesktopMachinePickerTests
{
    /// <summary>
    ///  Every machine of the catalog is in the picker once, so one added to the catalog cannot be left out of it.
    /// </summary>
    [TestMethod]
    public void EveryCatalogMachineIsListedOnce() =>
        MachineDirectory.Machines.SelectMany(machine => machine.Variants).Select(variant => variant.Machine)
            .Should().BeEquivalentTo(MachineCatalog.Machines);

    /// <summary>
    ///  Each group's machines are listed together, and VS Code's lists have the same groups in the same order.
    /// </summary>
    [TestMethod]
    public void GroupsAreTheExtensions()
    {
        string source = File.ReadAllText(Path.Join(RepositoryRoot(), "extension", "src", "machines.ts"));
        source = source[source.IndexOf("export const machineGroups", StringComparison.Ordinal)..];
        source = source[..source.IndexOf("];", StringComparison.Ordinal)];
        Dictionary<string, string> groups = [];
        List<string> labels = [];
        foreach (Match group in ExtensionGroups().Matches(source))
        {
            labels.Add(group.Groups[1].Value);
            foreach (string machine in group.Groups[2].Value.Split(','))
            {
                groups.Add(machine.Trim(' ', '"'), labels[^1]);
            }
        }

        MachineDirectory.Groups.Should().Equal(labels);
        MachineDirectory.Machines.Select(row => row.Group).Should().Equal(
            labels.SelectMany(label => MachineDirectory.Machines.Where(row => row.Group == label)).Select(row => row.Group));

        foreach (PickerMachine row in MachineDirectory.Machines)
        {
            foreach (PickerVariant variant in row.Variants)
            {
                groups[variant.Machine.Configuration["machine"]].Should().Be(row.Group, variant.Machine.Label);
            }
        }
    }

    /// <summary>
    ///  A maker finds its machines in whichever group they are.
    /// </summary>
    [TestMethod]
    public void SearchFindsMakersInOtherGroups()
    {
        string[] found = [.. MachineDirectory.Search("tandy").Select(row => row.Machine.Label)];
        found.Should().Contain(["Tandy 1000", "Tandy 102", "TRS-80 Model I", "TRS-80 Color Computer 3"]).And.NotContain("Dragon 32");
        MachineDirectory.Search("coco clones").Select(row => row.Machine.Label).Should().Contain(["CP 400", "Dragon 32"]);
        MachineDirectory.Search("radio shack").Select(row => row.Machine.Label).Should().Contain("Tandy 1000").And.NotContain("IBM PC");
        MachineDirectory.Search("acorn").Select(row => row.Machine.Label)
            .Should().BeEquivalentTo("BBC Micro Model B", "BBC Micro Model A");
    }

    /// <summary>
    ///  A row says what it is, and each of several versions has a name of its own.
    /// </summary>
    [TestMethod]
    public void RowsAndVersionsAreNamed()
    {
        MachineDirectory.Machines.Select(machine => machine.Label).Should().OnlyHaveUniqueItems();
        foreach (PickerMachine machine in MachineDirectory.Machines)
        {
            machine.Summary.Should().NotBeEmpty(machine.Label);
            if (machine.Variants.Count == 1) { continue; }
            machine.Variants.Select(variant => variant.Label).Should().OnlyHaveUniqueItems(machine.Label);
            machine.Variants.Should().OnlyContain(variant => variant.Label.Length != 0, machine.Label);
        }
    }

    /// <summary>
    ///  A machine is found first by the names people use for it, whatever the punctuation, accents and order.
    /// </summary>
    /// <param name="query">What is typed.</param>
    /// <param name="id">The catalog machine that comes first.</param>
    [TestMethod]
    [DataRow("c64", "c64")]
    [DataRow("commodore64", "c64")]
    [DataRow("64 commodore", "c64")]
    [DataRow("mac plus", "macplus")]
    [DataRow("Plus Mac", "macplus")]
    [DataRow("macplus", "macplus")]
    [DataRow("macse", "macse")]
    [DataRow("mac512k", "mac512k")]
    [DataRow("trs80model1", "trs80-model1-level2")]
    [DataRow("trs80model3", "trs80-model3")]
    [DataRow("bbcb", "bbcb")]
    [DataRow("iie 6502", "apple2-iie")]
    [DataRow("iigs 5.125", "apple2gs-rom03")]
    [DataRow("trs80", "trs80-model1-level2")]
    [DataRow("trs-80 model 1", "trs80-model1-level2")]
    [DataRow("level 1", "trs80-model1-level1")]
    [DataRow("trs80 level 1", "trs80-model1-level1")]
    [DataRow("model 3 level i", "trs80-model3-level1")]
    [DataRow("model 4", "trs80-model4")]
    [DataRow("coco", "coco1")]
    [DataRow("coco 3", "coco3")]
    [DataRow("apple 2", "apple2-ii")]
    [DataRow("apple ii+", "apple2-iiplus")]
    [DataRow("2+", "apple2-iiplus")]
    [DataRow("prológica", "cp400")]
    [DataRow("apple 2e", "apple2-iie-enhanced")]
    [DataRow("//e", "apple2-iie-enhanced")]
    [DataRow("iie original", "apple2-iie")]
    [DataRow("rom 03", "apple2gs-rom03")]
    [DataRow("apple ii", "apple2-ii")]
    [DataRow("800xl", "atari800xl")]
    [DataRow("st", "atarist")]
    [DataRow("1040st", "atarist")]
    [DataRow("mega st", "megast")]
    [DataRow("ti99", "ti99-4a")]
    [DataRow("99/4qi", "ti99-4qi")]
    [DataRow("ti-99/4", "ti99-4")]
    [DataRow("vic 20", "vic20")]
    [DataRow("zx81", "zx81")]
    [DataRow("zx80", "zx80")]
    [DataRow("timex", "ts1000")]
    [DataRow("pet business", "pet4032-business")]
    [DataRow("lisa", "lisa")]
    [DataRow("mousetext", "apple2-iie-enhanced")]
    public void SearchFindsAMachineByItsNames(string query, string id)
    {
        IReadOnlyList<(PickerMachine Machine, int Variant)> found = MachineDirectory.Search(query);
        found.Should().NotBeEmpty(query);
        found[0].Machine.Variants[found[0].Variant].Machine.Id.Should().Be(id, query);
    }

    /// <summary>
    ///  Every machine's row is found by its catalog name, which the picker shows at the bottom. The version chosen may
    ///  be another: "Apple IIe" is the catalog's name for the original one and the row's for both.
    /// </summary>
    [TestMethod]
    public void SearchFindsEveryCatalogLabel()
    {
        foreach (CatalogMachine machine in MachineCatalog.Machines)
        {
            MachineDirectory.Search(machine.Label).SelectMany(row => row.Machine.Variants).Select(variant => variant.Machine)
                .Should().Contain(machine);
        }
    }

    /// <summary>
    ///  A processor finds every machine with it, and nothing typed or a word no machine has finds none.
    /// </summary>
    [TestMethod]
    public void SearchFindsProcessorsAndNothingElse()
    {
        string[] found = [.. MachineDirectory.Search("68000").Select(row => row.Machine.Label)];
        found.Should().Contain(["Atari ST", "Apple Lisa 2", "Macintosh Plus"]).And.NotContain("Commodore 64");
        MachineDirectory.Search(" ").Should().BeEmpty();
        MachineDirectory.Search("commodore zebra").Should().BeEmpty();
    }

    /// <summary>
    ///  A machine used lately in two versions is one recent row, with the version used last.
    /// </summary>
    [TestMethod]
    public void RecentHasEachMachineOnce()
    {
        CatalogMachine Machine(string id) => MachineCatalog.Machines.First(machine => machine.Id == id);
        IReadOnlyList<(PickerMachine Machine, int Variant)> recent = MachineDirectory.Recent(
            [Machine("apple2-iie"), Machine("c64"), Machine("apple2-iie-enhanced"), Machine("c64")]);

        recent.Select(row => row.Machine.Variants[row.Variant].Machine.Id).Should().Equal("apple2-iie", "c64");
    }

    // A group of the extension's: its label, and its machine options.
    [GeneratedRegex("""\{ label: "([^"]+)", machines: \[([^\]]+)\] \}""")]
    private static partial Regex ExtensionGroups();

    private static string RepositoryRoot()
    {
        string? root = AppContext.BaseDirectory;
        while (root is not null && !File.Exists(Path.Join(root, "Retrocore.slnx")))
        {
            root = Path.GetDirectoryName(root);
        }

        return root ?? throw new InvalidOperationException("The repository root was not found.");
    }
}
