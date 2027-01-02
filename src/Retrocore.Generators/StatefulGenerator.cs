// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Microsoft.CodeAnalysis;
using Microsoft.CodeAnalysis.CSharp.Syntax;
using Microsoft.CodeAnalysis.Text;
using System.Text;

namespace Retrocore.Generators;

/// <summary>
///  Writes <c>IStateful</c> for each class with <c>[Stateful]</c>, from its fields, and refuses a field that can change
///  and that it can neither save nor is told to leave out.
/// </summary>
[Generator]
public sealed class StatefulGenerator : IIncrementalGenerator
{
    private const string States = "Retrocore.Machines.States";

    private static readonly DiagnosticDescriptor s_unclassified = new(
        id: "RCGEN040",
        title: "Field missing from save states",
        messageFormat: "{0}",
        category: "Build",
        defaultSeverity: DiagnosticSeverity.Error,
        isEnabledByDefault: true);

    /// <summary>
    ///  Registers the classes with the attribute.
    /// </summary>
    /// <param name="context">The incremental generator initialization context.</param>
    public void Initialize(IncrementalGeneratorInitializationContext context)
    {
        // Comparable text, and no symbols, so an unrelated edit writes nothing again.
        IncrementalValuesProvider<(string Name, string Source, string Problems)> classes = context.SyntaxProvider.ForAttributeWithMetadataName(
            $"{States}.StatefulAttribute",
            static (node, _) => node is ClassDeclarationSyntax,
            static (found, _) => Write((INamedTypeSymbol)found.TargetSymbol, found.TargetNode));

        context.RegisterSourceOutput(classes, static (output, item) =>
        {
            foreach (string problem in item.Problems.Split(['\n'], StringSplitOptions.RemoveEmptyEntries))
            {
                output.ReportDiagnostic(Diagnostic.Create(s_unclassified, Location.None, problem));
            }

            if (item.Problems.Length == 0)
            {
                output.AddSource(item.Name + ".State.g.cs", SourceText.From(item.Source, Encoding.UTF8));
            }
        });
    }

    private static (string Name, string Source, string Problems) Write(INamedTypeSymbol type, SyntaxNode node)
    {
        List<string> writes = [];
        List<string> reads = [];
        List<string> layout = [];
        List<string> problems = [];
        string? parent = type.BaseType is { } baseType && Has(baseType, "StatefulAttribute") ? Name(baseType) : null;
        if (parent is not null)
        {
            writes.Add($"        {parent}.WriteFields(self, writer);");
            reads.Add($"        {parent}.ReadFields(self, reader);");
        }
        else if (type.BaseType is { SpecialType: not SpecialType.System_Object } plain)
        {
            problems.Add($"{type.Name} is saved without its base, {plain.Name}: make that class [Stateful] too.\n");
        }

        // The fields the compiler makes of captured parameters are not among the type's members.
        if (node is ClassDeclarationSyntax { ParameterList.Parameters.Count: > 0 })
        {
            problems.Add($"{type.Name} has a primary constructor, whose captured parameters can't be seen: give it an ordinary one.\n");
        }

        foreach (IFieldSymbol field in type.GetMembers().OfType<IFieldSymbol>())
        {
            if (field.IsStatic || field.IsConst) { continue; }
            ISymbol member = field.AssociatedSymbol ?? field;
            if (Has(member, "NotStateAttribute")) { continue; }
            bool isFixed = field.IsReadOnly || member is IPropertySymbol { SetMethod: null or { IsInitOnly: true } };
            if (Has(member, "NotStateYetAttribute"))
            {
                // Whoever has one learns so as it is saved.
                writes.Add($"        writer.Object(self.{member.Name});");
                reads.Add($"        reader.Object(self.{member.Name});");
                continue;
            }

            string at = member is IPropertySymbol { ExplicitInterfaceImplementations: [{ } explicitly, ..] }
                ? $"(({Name(explicitly.ContainingType)})self).{explicitly.Name}"
                : "self." + member.Name;

            string? how = Field(field.Type, isFixed, at, writes, reads);
            if (how is null)
            {
                problems.Add($"{type.Name}.{member.Name} can change and can't be saved as a {field.Type.ToDisplayString()}: make that type [Stateful], or mark the field [NotState(\"why\")].\n");
            }
            else if (how.Length != 0)
            {
                layout.Add($"{member.Name}:{how};");
            }
        }

        if (type.GetMembers("StateRead").OfType<IMethodSymbol>().Any(method => method.Parameters.Length == 0))
        {
            reads.Add("        self.StateRead();");
        }

        string visibility = type.IsSealed ? "private" : "protected";
        string self = Name(type);
        string layoutOf = $"0x{Hash(string.Concat(layout)):X16}UL";
        string source = $$"""
            // <auto-generated/>
            #nullable enable
            #pragma warning disable CS1591, CS0109, CS0628
            {{(type.ContainingNamespace.IsGlobalNamespace ? "" : $"namespace {type.ContainingNamespace.ToDisplayString()};")}}

            partial class {{type.ToDisplayString(SymbolDisplayFormat.MinimallyQualifiedFormat)}} : global::{{States}}.IStateful
            {
                {{visibility}} new const ulong StateFields = unchecked({{layoutOf}}{{(parent is null ? "" : $" ^ ({parent}.StateFields * 31)")}});

                ulong global::{{States}}.IStateful.StateLayout => StateFields;

                void global::{{States}}.IStateful.WriteState(global::{{States}}.StateWriter writer) => WriteFields(this, writer);

                void global::{{States}}.IStateful.ReadState(global::{{States}}.StateReader reader) => ReadFields(this, reader);

                {{visibility}} static new void WriteFields({{self}} self, global::{{States}}.StateWriter writer)
                {
            {{string.Join("\n", writes)}}
                }

                {{visibility}} static new void ReadFields({{self}} self, global::{{States}}.StateReader reader)
                {
            {{string.Join("\n", reads)}}
                }
            }
            """;

        string name = type.ToDisplayString().Replace('<', '_').Replace('>', '_').Replace(", ", "_");
        return (name, source, string.Concat(problems));
    }

    // Writes a field, and gets what its bytes depend on, empty for one that is not state, or null for one it can't save.
    private static string? Field(ITypeSymbol type, bool isFixed, string at, List<string> writes, List<string> reads)
    {
        void Add(string write, string read)
        {
            writes.Add("        " + write);
            reads.Add("        " + read);
        }

        string name = Name(type);
        if (type is INamedTypeSymbol { OriginalDefinition.SpecialType: SpecialType.System_Nullable_T } nullable)
        {
            ITypeSymbol held = nullable.TypeArguments[0];
            if (isFixed) { return ""; }
            if (!held.IsUnmanagedType) { return null; }
            Add($"writer.Value<{Name(held)}>({at});", $"{at} = reader.Nullable<{Name(held)}>();");
            return Shape(held) + "?";
        }

        if (type.IsUnmanagedType)
        {
            if (isFixed) { return ""; }
            Add($"writer.Value<{name}>({at});", $"{at} = reader.Value<{name}>();");
            return Shape(type);
        }

        if (type.SpecialType == SpecialType.System_String)
        {
            if (isFixed) { return ""; }
            Add($"writer.Text({at});", $"{at} = reader.Text()!;");
            return "string";
        }

        if (type is IArrayTypeSymbol { Rank: 1 } array)
        {
            if (array.ElementType.IsUnmanagedType)
            {
                string element = Name(array.ElementType);
                Add(
                    $"writer.Values<{element}>({at});",
                    isFixed ? $"reader.Into<{element}>({at});" : $"{at} = reader.Values<{element}>()!;");

                return Shape(array.ElementType) + "[]";
            }

            if (!IsPart(array.ElementType)) { return null; }
            Add($"writer.Objects({at});", $"reader.Objects({at});");
            return "parts";
        }

        if (type is INamedTypeSymbol { TypeArguments.Length: 1 } list
            && list.OriginalDefinition.ToDisplayString() is "System.Collections.Generic.Queue<T>" or "System.Collections.Generic.List<T>" or "System.Collections.Generic.IReadOnlyList<T>"
            && ((INamedTypeSymbol)type).TypeArguments[0] is { } item)
        {
            if (!isFixed) { return null; }
            if (item.IsUnmanagedType && list.Name == "IReadOnlyList") { return ""; }
            if (item.IsUnmanagedType)
            {
                Add($"writer.Values<{Name(item)}>({at});", $"reader.Into<{Name(item)}>({at});");
                return Shape(item) + "*";
            }

            if (!IsPart(item)) { return null; }
            Add($"writer.Objects({at});", $"reader.Objects({at});");
            return "parts";
        }

        // How it was made: a connection it is given and keeps.
        if (type.TypeKind == TypeKind.Delegate && isFixed) { return ""; }
        if (!IsPart(type)) { return null; }
        Add($"writer.Object({at});", $"reader.Object({at});");
        return "part";
    }

    private static bool IsPart(ITypeSymbol type) =>
        Has(type, "StatefulAttribute")
            || type.ToDisplayString() == States + ".IStateful"
            || type.AllInterfaces.Any(one => one.ToDisplayString() == States + ".IStateful");

    private static bool Has(ISymbol? symbol, string attribute) => symbol is not null
        && symbol.GetAttributes().Any(one => one.AttributeClass is { } type && type.Name == attribute && type.ContainingNamespace.ToDisplayString() == States);

    private static string Name(ITypeSymbol type) => type.ToDisplayString(SymbolDisplayFormat.FullyQualifiedFormat);

    // What a value's bytes mean: an enum's numbers and a struct's fields, which can change while their names stay.
    private static string Shape(ITypeSymbol type)
    {
        if (type is INamedTypeSymbol { TypeKind: TypeKind.Enum, EnumUnderlyingType: { } underlying })
        {
            IEnumerable<string> names = type.GetMembers()
                .OfType<IFieldSymbol>()
                .Where(field => field.HasConstantValue)
                .Select(field => field.Name + field.ConstantValue);

            return $"{type.Name}={underlying.Name}{{{string.Join(",", names)}}}";
        }

        if (type.SpecialType != SpecialType.None || type.TypeKind != TypeKind.Struct) { return type.Name; }
        IEnumerable<string> fields = type.GetMembers()
            .OfType<IFieldSymbol>()
            .Where(field => !field.IsStatic)
            .Select(field => $"{field.Name}:{Shape(field.Type)}");

        return $"{type.Name}{{{string.Join(",", fields)}}}";
    }

    private static ulong Hash(string text)
    {
        ulong hash = 14695981039346656037;
        foreach (char character in text) { hash = unchecked((hash ^ character) * 1099511628211); }
        return hash;
    }
}
