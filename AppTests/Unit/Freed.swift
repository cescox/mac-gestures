import Foundation

/// Whether what `make` built was given back once nothing held it. The run loop is pumped first,
/// since an owner is commonly dropped a turn late.
@MainActor
func isFreed<Made: AnyObject>(after make: () -> Made) -> Bool {
    weak var made: Made?
    autoreleasepool { made = make() }
    for _ in 0..<40 where made != nil { CFRunLoopRunInMode(.defaultMode, 0.01, true) }
    return made == nil
}
