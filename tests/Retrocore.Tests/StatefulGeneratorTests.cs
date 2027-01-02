// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

extern alias Generator;
using Generator::Retrocore.Generators;
using Microsoft.CodeAnalysis;
using Microsoft.CodeAnalysis.CSharp;
using Retrocore.Machines.States;

namespace Retrocore.Tests;

/// <summary>
///  What <c>[Stateful]</c> writes from a class's fields, and the fields it refuses to leave out unsaid.
/// </summary>
[TestClass]
public sealed class StatefulGeneratorTests
{
    /// <summary>
    ///  Fields that change are written and read; constants, statics, values set once and those marked are not.
    /// </summary>
    [TestMethod]
    public void WritesTheFieldsThatChange()
    {
        GeneratorDriverRunResult result = Run("""
            [Stateful]
            public partial class Chip
            {
                private const int Size = 4;
                private static int s_made;
                private readonly int _clock = 1;
                private readonly byte[] _memory = new byte[Size];
                private int _count;
                private long? _due;
                public bool On { get; private set; }
                public int Model { get; init; }
                [NotState("The host's")]
                private object? _host;
            }
            """, out Compilation compilation);

        result.Diagnostics.Should().BeEmpty();
        compilation.GetDiagnostics().Where(one => one.Severity == DiagnosticSeverity.Error).Should().BeEmpty();
        string source = result.GeneratedTrees.Single().ToString();
        source.Should().ContainAll("self._memory", "self._count", "self._due", "self.On");
        source.Should().NotContainAny("s_made", "self._clock", "self.Model", "self._host");
    }

    /// <summary>
    ///  A field that changes and can't be saved, and a base that isn't saved, are errors that name them.
    /// </summary>
    [TestMethod]
    public void RefusesAFieldOrBaseItCannotSave()
    {
        GeneratorDriverRunResult result = Run("""
            public class Other { public int Value; }
            [Stateful]
            public partial class Chip : Other
            {
                private object? _card;
            }
            """, out _);

        result.Diagnostics.Select(one => one.Id).Should().Equal("RCGEN040", "RCGEN040");
        string said = string.Join("\n", result.Diagnostics.Select(one => one.GetMessage()));
        said.Should().Contain("Chip is saved without its base, Other").And.Contain("Chip._card can change");
        result.GeneratedTrees.Should().BeEmpty();
    }

    /// <summary>
    ///  A primary constructor's captured parameters are fields that the generator can't see, so the class is refused.
    /// </summary>
    [TestMethod]
    public void RefusesAPrimaryConstructor()
    {
        GeneratorDriverRunResult result = Run("[Stateful] public partial class Chip(int count) { public int Next() => ++count; }", out _);
        result.Diagnostics.Single().GetMessage().Should().Contain("primary constructor");
    }

    /// <summary>
    ///  A field added, renamed or given another type makes another layout, so an older state is refused, not misread.
    /// </summary>
    /// <param name="field">The field instead.</param>
    [TestMethod]
    [DataRow("private int _total;")]
    [DataRow("private uint _count;")]
    [DataRow("private int _count; private int _more;")]
    public void AnotherFieldIsAnotherLayout(string field)
    {
        Layout("private int _count;").Should().Be(Layout("private int _count;")).And.NotBe(Layout(field));

        static string Layout(string field) => Run($"[Stateful] public partial class Chip {{ {field} }}", out _)
            .GeneratedTrees.Single().ToString().Split('\n').Single(line => line.Contains("const ulong StateFields", StringComparison.Ordinal));
    }

    private static GeneratorDriverRunResult Run(string source, out Compilation output)
    {
        IEnumerable<MetadataReference> references = ((string)(AppContext.GetData("TRUSTED_PLATFORM_ASSEMBLIES") ?? ""))
            .Split(Path.PathSeparator)
            .Append(typeof(StatefulAttribute).Assembly.Location)
            .Distinct()
            .Select(path => MetadataReference.CreateFromFile(path));

        CSharpCompilation compilation = CSharpCompilation.Create(
            "States",
            [CSharpSyntaxTree.ParseText($"#nullable enable\nusing Retrocore.Machines.States;\n{source}")],
            references,
            new CSharpCompilationOptions(OutputKind.DynamicallyLinkedLibrary));

        return CSharpGeneratorDriver.Create(new StatefulGenerator())
            .RunGeneratorsAndUpdateCompilation(compilation, out output, out _)
            .GetRunResult();
    }
}
