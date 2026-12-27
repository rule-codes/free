import Algebra_Shape_Syntax
public import SwiftSyntax
import SwiftSyntaxBuilder

public enum Derivation {}

extension Derivation {
    public static func expansion(of declaration: EnumDeclSyntax) -> [DeclSyntax] {
        do throws(Algebra.Shape.Failure) { try Algebra.Shape.Syntax.Recursion.validate(declaration) } catch {
            return [parsed("#error(\(String(reflecting: String(describing: error))))")]
        }
        let access = Algebra.Shape.Syntax.Recursion.access(of: declaration)

        return [
            parsed(
                """
                \(access)indirect enum Free<Value> {
                    case pure(Value)
                    case suspend(Base<Free<Value>>)

                    \(access)func flatMap<Mapped>(_ transform: (Value) -> Free<Mapped>) -> Free<Mapped> {
                        switch self {
                        case .pure(let value): return transform(value)
                        case .suspend(let layer): return .suspend(layer.map { $0.flatMap(transform) })
                        }
                    }
                    \(access)func map<Mapped>(_ transform: (Value) -> Mapped) -> Free<Mapped> {
                        flatMap { .pure(transform($0)) }
                    }
                    \(access)func fold<Result>(pure: (Value) -> Result, suspend: (Base<Result>) -> Result) -> Result {
                        switch self {
                        case .pure(let value): return pure(value)
                        case .suspend(let layer): return suspend(layer.map { $0.fold(pure: pure, suspend: suspend) })
                        }
                    }
                    \(access)func joined<Inner>() -> Free<Inner> where Value == Free<Inner> {
                        flatMap { $0 }
                    }
                }
                """
            )
        ]
    }

    private static func parsed(_ source: String) -> DeclSyntax { DeclSyntax(stringLiteral: source) }
}
