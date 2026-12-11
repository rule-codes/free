import SwiftSyntax
import SwiftSyntaxMacros

@frozen public struct Macro: MemberMacro {}

extension Macro {
    public static func expansion(
        of _: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        conformingTo _: [TypeSyntax],
        in _: some MacroExpansionContext
    ) throws(MacroExpansionErrorMessage) -> [DeclSyntax] {
        guard let declaration = declaration.as(EnumDeclSyntax.self) else {
            throw MacroExpansionErrorMessage("@Free applies to an enum declaration only.")
        }
        return Derivation.expansion(of: declaration)
    }
}
