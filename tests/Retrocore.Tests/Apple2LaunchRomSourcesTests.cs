// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug;
using Retrocore.Documentation;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;

namespace Retrocore.Tests;

/// <summary>
///  Checks the handoff from the installed ROM to the source map without assuming the SDK files stay unchanged.
/// </summary>
[TestClass]
public sealed class Apple2LaunchRomSourcesTests
{
    private const Apple2Model Model = Apple2Model.IIeEnhanced;
    private const ushort Entry = 0xD000;
    private const string Source = ";; Returns.\n;; Keeps: X\nEntry:\n    rts\n";
    private const string EditedSource = ";; Returns.\n;; Keeps: Y\nNewer:\n    rts\n";

    /// <summary>
    ///  When two independently built chips have errors, the first source's diagnostic is reported.
    /// </summary>
    [TestMethod]
    public void ParallelBuildReportsTheFirstBadRom()
    {
        InSdk((folder, _, _) =>
        {
            Directory.CreateDirectory(Path.Join(folder, "System"));
            File.WriteAllText(SdkModules.FirmwarePath(Model, folder), ".error \"first ROM error\"\n");
            File.WriteAllText(Path.Join(folder, "System", "Monitor.asm"), ".error \"second ROM error\"\n");
            InvalidDataException failure = Assert.ThrowsExactly<InvalidDataException>(() => SdkModules.BuildRoms(Model, folder));
            failure.Message.Should().Be("first ROM error");
        });
    }

    /// <summary>
    ///  The Monitor precedes the loaded modules, and IIe firmware follows them; the IIc only adds the loaded modules.
    /// </summary>
    /// <param name="model">The Apple II model whose modules are installed.</param>
    [TestMethod]
    [DataRow(Apple2Model.II)]
    [DataRow(Apple2Model.IIPlus)]
    [DataRow(Apple2Model.IIe)]
    [DataRow(Apple2Model.IIeEnhanced)]
    [DataRow(Apple2Model.IIc)]
    public void ParallelModulesKeepLaunchOrder(Apple2Model model)
    {
        InSdk((folder, _, _) =>
        {
            string system = Directory.CreateDirectory(Path.Join(folder, "System")).FullName;
            Write(Path.Join(system, "Monitor.asm"), "MonitorEntry");
            if (model.IsIIe()) { Write(SdkModules.FirmwarePath(model, folder), "FirmwareEntry"); }
            Write(SdkModules.DosPath("Dos33.asm", folder), "DosEntry");
            Write(SdkModules.DosPath("Dos32.asm", folder), "Dos32Entry");
            Write(SdkModules.IntegerBasicPath(folder), "IntegerEntry");
            Write(SdkModules.ProgrammersAidPath(folder), "AidEntry");

            DebugInfo debug = new();
            AssemblyResult? integer;
            List<string> expected = [];
            if (model == Apple2Model.IIc)
            {
                integer = SdkModules.AddLoadedTo(debug, folder);
            }
            else
            {
                SdkModules.AddTo(debug, model, folder, out integer, out _, out _);
                expected.AddRange(["Entry", "MonitorEntry"]);
            }

            bool board = model is Apple2Model.II or Apple2Model.IIPlus;
            expected.AddRange(["DosEntry", "DosEntry", "Dos32Entry", "IntegerEntry", "IntegerEntry"]);
            if (board) { expected.Add("IntegerEntry"); }
            expected.AddRange(["AidEntry", "AidEntry"]);
            if (board) { expected.Add("AidEntry"); }
            if (model.IsIIe()) { expected.Add("FirmwareEntry"); }

            Assert.IsNotNull(integer);
            Assert.IsTrue(integer.Symbols.ContainsKey("IntegerEntry"));
            debug.Modules.Cast<SourceMapModule>()
                .SelectMany(module => module.Labels.Select(label => label.Name)).Should().Equal(expected);

            static void Write(string path, string label)
            {
                Directory.CreateDirectory(Path.GetDirectoryName(path) ?? throw new AssertFailedException(path));
                File.WriteAllText(path, $"{label}:\n    rts\n");
            }
        });
    }

    /// <summary>
    ///  Cache hits reuse the sections but cannot hide source edits or replace a full debugger assembly.
    /// </summary>
    [TestMethod]
    public void CachedRomImagesFollowContentAndOptions()
    {
        InSdk((folder, path, include) =>
        {
            File.WriteAllText(include, ".if ENHNCD\n.byte $10\n.else\n.byte $20\n.endif\n");
            DateTime stamp = File.GetLastWriteTimeUtc(include);
            AssemblyResult first = Build(Model);
            AssemblyResult hit = Build(Model);
            Assert.AreSame(first.Sections, hit.Sections);
            Assert.IsEmpty(hit.SourceMap);
            Assert.AreEqual((byte)0x20, SdkModules.AppleSoftImage(Build(Apple2Model.IIe)).Span[0]);

            File.WriteAllText(include, File.ReadAllText(include).Replace("$10", "$11", StringComparison.Ordinal));
            File.SetLastWriteTimeUtc(include, stamp);
            Assert.AreEqual((byte)0x11, SdkModules.AppleSoftImage(Build(Model)).Span[0]);
            Assert.AreEqual((byte)0x11, SdkModules.AppleSoftImage(Build(Model)).Span[0]);

            Assert.IsNotEmpty(SdkModules.AssembleAppleSoft(path, Model).SourceMap);

            AssemblyResult Build(Apple2Model model)
            {
                using SdkRomImageScope images = new();
                return SdkModules.AssembleAppleSoft(path, model);
            }
        });
    }

    /// <summary>
    ///  The same successful assembly describes ROM, but not identical opcodes in language-card RAM.
    /// </summary>
    [TestMethod]
    public void ReusesMatchingAssemblyWithoutChangingItsMemoryArea()
    {
        InSdk((folder, path, _) =>
        {
            Apple2LaunchRomSources sources = new(folder, Model, autostart: true);
            AssemblyResult boot = SdkModules.AssembleAppleSoft(path, Model, sources.AppleSoft);
            DebugInfo debug = new();
            AssemblyResult? mapped = AddTo(debug, folder, sources);
            Assert.AreSame(boot, mapped);
            Assert.AreSame(boot, SdkModules.AssembleAppleSoft(path, Model, sources.AppleSoft));

            byte[] rom = new byte[16384];
            SdkModules.AppleSoftImage(boot).CopyTo(rom.AsMemory(start: 0x1000));
            Apple2Machine machine = new(Model, new Apple2Roms(rom, new byte[4096]));
            using Apple2DebugTarget target = new(machine, Model);
            target.Peek(Entry).Should().Be(0x60);
            debug.Position(target, Entry).Should().NotBeNull();

            machine.Bus.Read(0xC083);
            machine.Bus.Read(0xC083);
            machine.Bus.Write(Entry, value: 0x60);
            target.Peek(Entry).Should().Be(0x60);
            debug.Position(target, Entry).Should().BeNull();
        });
    }

    /// <summary>
    ///  An include edit reports errors or replaces symbols and contracts, even with unchanged size and timestamp.
    /// </summary>
    [TestMethod]
    public void ReassemblesChangedIncludeAndDoesNotKeepFailures()
    {
        InSdk((folder, path, include) =>
        {
            DateTime stamp = File.GetLastWriteTimeUtc(include);
            Apple2LaunchRomSources sources = new(folder, Model, autostart: true);
            SdkModules.AssembleAppleSoft(path, Model, sources.AppleSoft);
            File.WriteAllText(include, ".error \"changed ROM include\"\n");
            InvalidDataException failure = Assert.ThrowsExactly<InvalidDataException>(() => AddTo(new(), folder, sources));
            failure.Message.Should().Contain("changed ROM include");

            File.WriteAllText(include, Source);
            AssemblyResult boot = SdkModules.AssembleAppleSoft(path, Model, sources.AppleSoft);
            File.WriteAllText(include, EditedSource);
            File.SetLastWriteTimeUtc(include, stamp);
            DebugInfo debug = new();
            AssemblyResult? mapped = AddTo(debug, folder, sources);
            Assert.AreNotSame(boot, mapped);
            debug.Resolve("Newer").Should().Be(Entry);
            DocumentationResolver resolver = new(debug.Modules.Single().Documentation);
            DebugRegisters registers = new(M6502Isa.Description);
            DebugContract contract = DebugContracts.Build(resolver, "Enhanced", registers)[Entry];
            contract.Registers.Should().Equal("Y");
        });
    }

    /// <summary>
    ///  The same source path does not allow an assembly with the Enhanced symbols to describe the original IIe.
    /// </summary>
    [TestMethod]
    public void RebuildsForAnotherModel()
    {
        InSdk((folder, path, include) =>
        {
            File.WriteAllText(include, ".if ENHNCD\nEnhanced:\n    rts\n.else\nOriginal:\n    rts\n.endif\n");
            Apple2LaunchRomSources sources = new(folder, Model, autostart: true);
            SdkModules.AssembleAppleSoft(path, Model, sources.AppleSoft);

            DebugInfo debug = new();
            SdkModules.AddTo(debug, Apple2Model.IIe, folder, out _, out _, out _, autostart: true, launchSources: sources);
            debug.Resolve("Original").Should().Be(Entry);
        });
    }

    /// <summary>
    ///  An assembly that found an include via fallback is not reused, even if the fallback file is unchanged.
    /// </summary>
    [TestMethod]
    public void DoesNotReuseAssemblyWithFallbackInclude()
    {
        InSdk((folder, path, _) =>
        {
            string shared = Directory.CreateDirectory(Path.Join(folder, "Microsoft6502Basic")).FullName;
            File.WriteAllText(Path.Join(shared, OverlayBaseResolver.BaseName), Source);
            File.WriteAllText(path, $".org $D000\n.include \"{OverlayBaseResolver.BaseName}\"\n");
            Apple2LaunchRomSources sources = new(folder, Model, autostart: true);
            AssemblyResult boot = SdkModules.AssembleAppleSoft(path, Model, sources.AppleSoft);

            DebugInfo debug = new();
            AssemblyResult? mapped = AddTo(debug, folder, sources);
            Assert.AreNotSame(boot, mapped);
            debug.Resolve("Entry").Should().Be(Entry);
        });
    }

    /// <summary>
    ///  A definition-expanded dialect override can introduce a build-time dependency from an unchanged file.
    /// </summary>
    [TestMethod]
    public void DoesNotReuseAssemblyWithDefinitionExpandedDialect()
    {
        InSdk((folder, path, include) =>
        {
            File.WriteAllText(path, ".define D dialect\n.include \"Body.asm\" D=ca65\n");
            File.WriteAllText(include, ".dword .time\n");
            Apple2LaunchRomSources sources = new(folder, Model, autostart: true);
            AssemblyResult boot = SdkModules.AssembleAppleSoft(path, Model, sources.AppleSoft);

            Assert.AreNotSame(boot, SdkModules.AssembleAppleSoft(path, Model, sources.AppleSoft));
        });
    }

    /// <summary>
    ///  The same Monitor path is reusable for the matching variant, not for the II's other Monitor.
    /// </summary>
    [TestMethod]
    public void ReusesOnlyTheMatchingMonitorVariant()
    {
        InSdk((folder, _, _) =>
        {
            string system = Directory.CreateDirectory(Path.Join(folder, "System")).FullName;
            string monitor = Path.Join(system, "Monitor.asm");
            File.WriteAllText(monitor, ".if MONITOR = 1\nAutostart:\n    rts\n.else\nOriginal:\n    nop\n.endif\n");
            Apple2LaunchRomSources sources = new(folder, Apple2Model.II, autostart: true);
            AssemblyResult boot = SdkModules.AssembleSystem(
                monitor,
                SdkModules.MonitorOrigin,
                SdkModules.MonitorSize,
                Apple2Model.II,
                autostart: true,
                launchAssembly: sources.Monitor);

            DebugInfo original = new();
            SdkModules.AddTo(
                original,
                Apple2Model.II,
                folder,
                out _,
                out AssemblyResult? originalImage,
                out _,
                launchSources: sources);

            Assert.AreNotSame(boot, originalImage);
            original.Resolve("Original").Should().Be(SdkModules.MonitorOrigin);

            SdkModules.AddTo(
                new(),
                Apple2Model.II,
                folder,
                out _,
                out AssemblyResult? autostartImage,
                out _,
                autostart: true,
                launchSources: sources);

            Assert.AreSame(boot, autostartImage);
        });
    }

    /// <summary>
    ///  Both DOS 3.3 revisions keep their own assemblies when rebuilding the SDK modules.
    /// </summary>
    [TestMethod]
    public void ReusesSeparateDosRevisions()
    {
        InSdk((folder, _, _) =>
        {
            Directory.CreateDirectory(Path.Join(folder, "Dos"));
            string path = SdkModules.DosPath("Dos33.asm", folder);
            File.WriteAllText(path, ".if YEAR = 1983\nNewest:\n    rts\n.else\nOldest:\n    nop\n.endif\n");
            Apple2LaunchRomSources sources = new(folder, Model, autostart: true);

            AddTo(new(), folder, sources);
            AssemblyResult newest = sources.Dos33From1983.Find(path) ?? throw new AssertFailedException("No 1983 DOS.");
            AssemblyResult oldest = sources.Dos33From1980.Find(path) ?? throw new AssertFailedException("No 1980 DOS.");
            DebugInfo debug = new();
            AddTo(debug, folder, sources);

            Assert.AreSame(newest, sources.Dos33From1983.Find(path));
            Assert.AreSame(oldest, sources.Dos33From1980.Find(path));
            debug.Resolve("Newest").Should().Be(SdkModules.DosOrigin);
            debug.Resolve("Oldest").Should().Be(SdkModules.DosOrigin);
        });
    }

    private static AssemblyResult? AddTo(DebugInfo debug, string folder, Apple2LaunchRomSources sources)
    {
        return SdkModules.AddTo(debug, Model, folder, out _, out _, out _, autostart: true, launchSources: sources);
    }

    private static void InSdk(Action<string, string, string> action)
    {
        string folder = Path.Join(AppContext.BaseDirectory, $"launch-roms-{Guid.NewGuid():N}");
        string path = SdkModules.AppleSoftPath(folder);
        string basic = Directory.CreateDirectory(Path.Join(folder, "AppleSoft")).FullName;
        string include = Path.Join(basic, "Body.asm");
        try
        {
            File.WriteAllText(path, ".org $D000\n.include \"Body.asm\"\n");
            File.WriteAllText(include, Source);
            action(folder, path, include);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }
}
