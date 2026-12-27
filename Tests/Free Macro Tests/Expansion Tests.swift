import Free_Macro
import SwiftParser
import SwiftSyntax
import SwiftSyntaxMacroExpansion
import SwiftSyntaxMacros
import Testing

private func declaration(_ source: String) -> (any DeclGroupSyntax)? {
    Parser.parse(source: source).statements.first?.item.as(DeclSyntax.self)?.asProtocol((any DeclGroupSyntax).self)
}

private func expansion(_ source: String) -> String? {
    guard let enumeration = declaration(source)?.as(EnumDeclSyntax.self) else { return nil }
    return Derivation.expansion(of: enumeration).map(\.description).joined(separator: "\n")
}

enum `Expansion Tests` {}

extension `Expansion Tests` {
    @Suite
    struct `Free expansion` {
        @Test
        func `the carrier needs the enum's Base type and its map`() throws {
            let expanded = try #require(
                expansion(
                    """
                    indirect enum Natural {
                        case zero
                        case successor(Natural)
                    }
                    """
                )
            )
            #expect(expanded.contains("case suspend(Base<Free<Value>>)"))
            #expect(expanded.contains("layer.map"))
        }

        @Test
        func `the generated members take the enum's access level`() throws {
            let expanded = try #require(
                expansion(
                    """
                    public indirect enum Natural {
                        case zero
                        case successor(Natural)
                    }
                    """
                )
            )
            #expect(expanded.contains("public indirect enum Free<Value>"))
            #expect(expanded.contains("public func flatMap"))
            #expect(expanded.contains("public func fold"))
        }

        @Test
        func `the expansion is the free carrier with flatMap, map, fold and joined`() {
            let expected = """
                public indirect enum Free<Value> {
                    case pure(Value)
                    case suspend(Base<Free<Value>>)

                    public func flatMap<Mapped>(_ transform: (Value) -> Free<Mapped>) -> Free<Mapped> {
                        switch self {
                        case .pure(let value): return transform(value)
                        case .suspend(let layer): return .suspend(layer.map { $0.flatMap(transform) })
                        }
                    }
                    public func map<Mapped>(_ transform: (Value) -> Mapped) -> Free<Mapped> {
                        flatMap { .pure(transform($0)) }
                    }
                    public func fold<Result>(pure: (Value) -> Result, suspend: (Base<Result>) -> Result) -> Result {
                        switch self {
                        case .pure(let value): return pure(value)
                        case .suspend(let layer): return suspend(layer.map { $0.fold(pure: pure, suspend: suspend) })
                        }
                    }
                    public func joined<Inner>() -> Free<Inner> where Value == Free<Inner> {
                        flatMap { $0 }
                    }
                }
                """
            #expect(expansion("public indirect enum Natural { case zero; case successor(Natural) }") == expected)
        }

        @Test
        func `applying Free to anything other than an enum fails expansion`() throws {
            let group = try #require(declaration("struct Natural {}"))
            let attribute = AttributeSyntax(attributeName: IdentifierTypeSyntax(name: .identifier("Free")))
            #expect(throws: SwiftSyntaxMacros.MacroExpansionErrorMessage.self) {
                try Macro.expansion(of: attribute, providingMembersOf: group, conformingTo: [], in: BasicMacroExpansionContext())
            }
        }

        @Test
        func `an enum whose cases cannot be read as a polynomial expands to an error with the reason`() throws {
            let expanded = try #require(
                expansion(
                    """
                    indirect enum Stream {
                        case next(() -> Stream)
                    }
                    """
                )
            )
            #expect(expanded.hasPrefix("#error(\""))
            #expect(!expanded.hasPrefix("#error(\"\")"))
        }
    }
}
