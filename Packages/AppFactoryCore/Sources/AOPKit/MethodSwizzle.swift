import Foundation
#if canImport(ObjectiveC)
import ObjectiveC

public enum MethodSwizzler {
    public static func swizzle(_ cls: AnyClass, original: Selector, swizzled: Selector) {
        guard let originalMethod = class_getInstanceMethod(cls, original),
              let swizzledMethod = class_getInstanceMethod(cls, swizzled) else {
            return
        }
        let didAdd = class_addMethod(cls, original,
            method_getImplementation(swizzledMethod),
            method_getTypeEncoding(swizzledMethod))
        if didAdd {
            class_replaceMethod(cls, swizzled,
                method_getImplementation(originalMethod),
                method_getTypeEncoding(originalMethod))
        } else {
            method_exchangeImplementations(originalMethod, swizzledMethod)
        }
    }
}
#endif
