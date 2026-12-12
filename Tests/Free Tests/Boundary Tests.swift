import Free
import Functor_Base_Macro
import Testing

@FunctorBase
@Free
private indirect enum Count {
    case zero
    case successor(Count)
}

@FunctorBase
@Free
private indirect enum Tree {
    case leaf
    case node(Tree, Tree)
}

private func describe(_ value: Tree.Free<Int>) -> String {
    value.fold(
        pure: { "\($0)" },
        suspend: { layer in
            switch layer {
            case .leaf: "leaf"
            case .node(let left, let right): "node(\(left), \(right))"
            }
        }
    )
}

private func evaluate(_ value: Count.Free<Int>) -> Int {
    value.fold(
        pure: { $0 },
        suspend: { layer in
            switch layer {
            case .zero: 0
            case .successor(let child): child + 1
            }
        }
    )
}

enum `Boundary Tests` {}

extension `Boundary Tests` {
    @Suite
    struct `Free boundaries` {
        @Test
        func `a pure value folds through the pure interpretation`() {
            #expect(evaluate(.pure(42)) == 42)
        }

        @Test
        func `a suspended base case folds without a value`() {
            #expect(evaluate(.suspend(.zero)) == 0)
        }

        @Test
        func `flatMap on a pure value applies the transform`() {
            let transform: (Int) -> Count.Free<Int> = { .suspend(.successor(.pure($0 * 2))) }
            #expect(evaluate(Count.Free<Int>.pure(5).flatMap(transform)) == evaluate(transform(5)))
        }

        @Test
        func `flatMap with pure gives the same carrier`() {
            let value = Tree.Free<Int>.suspend(.node(.suspend(.node(.pure(1), .suspend(.leaf))), .pure(2)))
            #expect(describe(value.flatMap { .pure($0) }) == describe(value))
        }

        @Test
        func `flatMap is associative`() {
            let value = Tree.Free<Int>.suspend(.node(.pure(1), .suspend(.node(.pure(2), .suspend(.leaf)))))
            let first: (Int) -> Tree.Free<Int> = { .suspend(.node(.pure($0), .pure($0 + 1))) }
            let second: (Int) -> Tree.Free<Int> = { .suspend(.node(.suspend(.leaf), .pure($0 * 10))) }
            #expect(
                describe(value.flatMap(first).flatMap(second))
                    == describe(value.flatMap { first($0).flatMap(second) })
            )
        }

        @Test
        func `map reaches values under suspended layers`() {
            let value = Count.Free<Int>.suspend(.successor(.suspend(.successor(.pure(1)))))
            #expect(evaluate(value.map { $0 + 10 }) == 13)
        }

        @Test
        func `joined flattens nested carriers`() {
            let nested = Count.Free<Count.Free<Int>>.suspend(.successor(.pure(.suspend(.successor(.pure(3))))))
            #expect(evaluate(nested.joined()) == 5)
        }

        @Test
        func `flatMap replaces every pure leaf and keeps every layer above it`() {
            let value = Tree.Free<Int>.suspend(.node(.suspend(.node(.pure(1), .suspend(.leaf))), .pure(2)))
            let substituted = value.flatMap { number in Tree.Free<Int>.suspend(.node(.pure(number), .pure(number * 10))) }
            #expect(describe(substituted) == "node(node(node(1, 10), leaf), node(2, 20))")
        }

        @Test
        func `map is flatMap followed by pure`() {
            let value = Tree.Free<Int>.suspend(.node(.pure(1), .suspend(.node(.pure(2), .suspend(.leaf)))))
            #expect(describe(value.map { $0 * 3 }) == describe(value.flatMap { .pure($0 * 3) }))
        }

        @Test
        func `joined is flatMap with the identity transform`() {
            let nested = Tree.Free<Tree.Free<Int>>.suspend(.node(.pure(.pure(1)), .pure(.suspend(.leaf))))
            #expect(describe(nested.joined()) == describe(nested.flatMap { $0 }))
        }

        @Test
        func `fold interprets every leaf with pure and every layer bottom-up with suspend`() {
            var order: [String] = []
            let value = Tree.Free<Int>.suspend(.node(.suspend(.node(.pure(1), .pure(2))), .pure(3)))
            let total = value.fold(
                pure: { number in
                    order.append("\(number)")
                    return number
                },
                suspend: { layer in
                    switch layer {
                    case .leaf:
                        order.append("leaf")
                        return 0

                    case .node(let left, let right):
                        order.append("node(\(left), \(right))")
                        return left + right
                    }
                }
            )
            #expect(total == 6)
            #expect(order == ["1", "2", "node(1, 2)", "3", "node(3, 3)"])
        }
    }
}
