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
