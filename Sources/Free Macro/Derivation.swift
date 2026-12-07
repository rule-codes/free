import Algebra_Shape_Macro_Support
public import SwiftSyntax
import SwiftSyntaxBuilder

public enum Derivation {}

extension Derivation {
    public static func expansion(of declaration: EnumDeclSyntax) -> [DeclSyntax] {
        do throws(Algebra.Shape.Failure) { return try derive(declaration) } catch {
            return [DeclSyntax(stringLiteral: "#error(\(String(reflecting: String(describing: error))))")]
        }
    }

    /// Every failure of the derivation is an `Algebra.Shape.Failure` with the same description.
    private static func derive(_ declaration: EnumDeclSyntax) throws(Algebra.Shape.Failure) -> [DeclSyntax] {
        do {
            let variable = Algebra.Shape.Variable("Recursion")
            let layer = try Algebra.Shape.Syntax.Recursion.polynomial(of: declaration, variable: variable)
            let carrier = try Algebra.Shape.Recursion.free(layer: layer.expression, variable: variable, returning: .atom(.init("Value")))

            let representation = Algebra.Shape.Syntax.Interpretation(
                atoms: [.init("Value"): TypeSyntax(stringLiteral: "Value")],
                representations: [layer.expression: TypeSyntax(stringLiteral: "Base<Free<Value>>")]
            )
            let access = Algebra.Shape.Syntax.Recursion.access(of: declaration)

            guard case .sum(let alternatives) = carrier.body else { throw Algebra.Shape.Failure("free carrier requires a sum") }
            var lines: [String] = []
            for (name, alternative) in zip(["pure", "suspend"], alternatives) {
                lines.append("case \(name)(\(try representation.type(alternative)))")
            }
            let cases = lines.joined(separator: "\n")
            return [
                """
                \(raw: access)indirect enum Free<Value> {
                    \(raw: cases)

                    /// Substitution, the canonical bind of the free carrier.
                    \(raw: access)func flatMap<Mapped>(_ transform: (Value) -> Free<Mapped>) -> Free<Mapped> {
                        switch self {
                        case .pure(let value): return transform(value)
                        case .suspend(let layer): return .suspend(layer.map { $0.flatMap(transform) })
                        }
                    }
                    \(raw: access)func map<Mapped>(_ transform: (Value) -> Mapped) -> Free<Mapped> {
                        flatMap { .pure(transform($0)) }
                    }
                    /// The unique finite fold for the supplied generator and layer interpretations.
                    \(raw: access)func fold<Result>(pure: (Value) -> Result, suspend: (Base<Result>) -> Result) -> Result {
                        switch self {
                        case .pure(let value): return pure(value)
                        case .suspend(let layer): return suspend(layer.map { $0.fold(pure: pure, suspend: suspend) })
                        }
                    }
                    \(raw: access)func joined<Inner>() -> Free<Inner> where Value == Free<Inner> {
                        flatMap { $0 }
                    }
                }
                """
            ]
        } catch {
            throw Algebra.Shape.Failure(String(describing: error))
        }
    }
}
