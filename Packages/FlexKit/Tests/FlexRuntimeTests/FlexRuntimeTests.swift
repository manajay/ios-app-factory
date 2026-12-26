import Testing
import Foundation
import JavaScriptCore
@testable import FlexRuntime

@Suite("FlexRuntime Tests")
struct FlexRuntimeTests {
    private func makeRuntime() -> FlexRuntime {
        let runtime = FlexRuntime()
        runtime.start()
        return runtime
    }

    @Test("Runtime can be started")
    func testStart() {
        let runtime = FlexRuntime()
        runtime.start()
        // Should not throw
    }

    @Test("Runtime can evaluate simple JS")
    func testEvaluateSimple() throws {
        let runtime = makeRuntime()
        let result = try runtime.evaluate(script: "1 + 1")
        #expect(result.toInt32() == 2)
    }

    @Test("Runtime can evaluate string JS")
    func testEvaluateString() throws {
        let runtime = makeRuntime()
        let result = try runtime.evaluate(script: "'hello' + ' ' + 'world'")
        #expect(result.toString() == "hello world")
    }

    @Test("Runtime can evaluate array JS")
    func testEvaluateArray() throws {
        let runtime = makeRuntime()
        let result = try runtime.evaluate(script: "[1, 2, 3]")
        let array = result.toSwiftArray()
        #expect(array?.count == 3)
    }

    @Test("Runtime returns undefined for invalid JS")
    func testInvalidJS() throws {
        let runtime = makeRuntime()
        // Invalid JS returns undefined rather than throwing in some cases
        let result = try runtime.evaluate(script: "invalidVariable")
        #expect(result.isUndefined)
    }

    @Test("Runtime throws when not started")
    func testNotStarted() {
        let runtime = FlexRuntime()
        #expect(throws: FlexRuntimeError.self) {
            try runtime.evaluate(script: "1 + 1")
        }
    }

    @Test("Runtime can register and call Swift function")
    func testRegisterFunction() throws {
        let runtime = makeRuntime()
        var called = false
        runtime.register(name: "testFunc") { args in
            called = true
            return "result"
        }
        let result = try runtime.evaluate(script: "testFunc()")
        #expect(called)
        #expect(result.toString() == "result")
    }

    @Test("Runtime can get value at path")
    func testGetPath() throws {
        let runtime = makeRuntime()
        try runtime.evaluate(script: "FlexKit.Test = { value: 42 }")
        let value = runtime.get(path: "FlexKit.Test.value")
        #expect(value?.toInt32() == 42)
    }

    @Test("Runtime console.log works")
    func testConsoleLog() throws {
        let runtime = makeRuntime()
        // Should not throw
        _ = try runtime.evaluate(script: "console.log('test message')")
    }

    @Test("Runtime can handle async with Promise")
    func testAsyncPromise() throws {
        let runtime = makeRuntime()
        runtime.register(name: "asyncFunc") { args in
            let context = runtime.jsContext
            let promiseConstructor = context.objectForKeyedSubscript("Promise")
            let executorBlock: @convention(block) (JSValue, JSValue) -> Void = { resolve, reject in
                DispatchQueue.global().async {
                    let result = JSValue(int32: 42, in: context)
                    _ = resolve.call(withArguments: [result as Any])
                }
            }
            return promiseConstructor?.construct(withArguments: [executorBlock])
        }

        let result = try runtime.evaluate(script: """
            asyncFunc().then(v => v * 2)
        """)
        // Result is a Promise, we can't easily test the resolved value synchronously
        #expect(result.isObject)
    }

    @Test("Runtime can evaluate math expressions")
    func testMathExpressions() throws {
        let runtime = makeRuntime()
        let result = try runtime.evaluate(script: "Math.sqrt(16)")
        #expect(result.toDouble() == 4.0)
    }

    @Test("Runtime can evaluate boolean expressions")
    func testBooleanExpressions() throws {
        let runtime = makeRuntime()
        let trueResult = try runtime.evaluate(script: "true && true")
        #expect(trueResult.toBool())

        let falseResult = try runtime.evaluate(script: "true && false")
        #expect(!falseResult.toBool())
    }
}
