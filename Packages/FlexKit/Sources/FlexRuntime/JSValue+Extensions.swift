import Foundation
import JavaScriptCore

/// Extensions for converting between JSValue and Swift types.
extension JSValue {
    /// Converts the JSValue to a Swift dictionary.
    public func toSwiftDictionary() -> [String: Any]? {
        guard isObject else { return nil }

        var result: [String: Any] = [:]
        guard let keys = context?.evaluateScript("Object.keys(this)").toSwiftArray() else {
            return nil
        }

        for key in keys {
            guard let keyString = key as? String,
                  let value = objectForKeyedSubscript(keyString) else {
                continue
            }
            result[keyString] = value.toSwiftValue()
        }

        return result
    }

    /// Converts the JSValue to a Swift array.
    public func toSwiftArray() -> [Any]? {
        guard let length = objectForKeyedSubscript("length").toInt32() as Int32? else {
            return nil
        }

        var result: [Any] = []
        for i in 0..<Int(length) {
            if let value = objectForKeyedSubscript(i) {
                result.append(value.toSwiftValue() ?? NSNull())
            }
        }
        return result
    }

    /// Converts the JSValue to a native Swift value.
    public func toSwiftValue() -> Any? {
        if isUndefined || isNull {
            return nil
        } else if isBoolean {
            return toBool()
        } else if isNumber {
            let doubleValue = toDouble()
            // Return Int if the number is a whole number
            if doubleValue == Double(Int64(doubleValue)) {
                return Int64(doubleValue)
            }
            return doubleValue
        } else if isString {
            return toString()
        } else if isArrayValue {
            return toSwiftArray()
        } else if isObject {
            return toSwiftDictionary()
        }
        return nil
    }

    /// Creates a JSValue from a Swift value in the given context.
    public static func from(_ value: Any?, in context: JSContext) -> JSValue {
        switch value {
        case nil:
            return JSValue(nullIn: context)
        case let bool as Bool:
            return JSValue(bool: bool, in: context)
        case let int as Int:
            return JSValue(int32: Int32(int), in: context)
        case let int64 as Int64:
            return JSValue(double: Double(int64), in: context)
        case let double as Double:
            return JSValue(double: double, in: context)
        case let float as Float:
            return JSValue(double: Double(float), in: context)
        case let string as String:
            return JSValue(object: string, in: context)
        case let array as [Any]:
            let jsArray = JSValue(newArrayIn: context)
            for (index, element) in array.enumerated() {
                jsArray?.setObject(JSValue.from(element, in: context), atIndexedSubscript: index)
            }
            return jsArray ?? JSValue(nullIn: context)
        case let dict as [String: Any]:
            let jsValue = JSValue(newObjectIn: context)
            for (key, val) in dict {
                jsValue?.setObject(JSValue.from(val, in: context), forKeyedSubscript: key as NSString)
            }
            return jsValue ?? JSValue(nullIn: context)
        default:
            return JSValue(object: String(describing: value), in: context)
        }
    }

    /// Whether this value is a JavaScript array.
    public var isArrayValue: Bool {
        return context?.globalObject
            .objectForKeyedSubscript("Array")?
            .invokeMethod("isArray", withArguments: [self])
            .toBool() ?? false
    }
}
