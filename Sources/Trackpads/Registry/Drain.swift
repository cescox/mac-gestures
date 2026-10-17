import IOKit

/// Empties an IOKit iterator, handing each service to `visit` and releasing every one. Not an
/// extension: `io_iterator_t` is a `UInt32`, so it would land on every such integer.
func drain(_ iterator: io_iterator_t, each visit: (io_service_t) -> Void = { _ in }) {
    while case let service = IOIteratorNext(iterator), service != 0 {
        visit(service)
        IOObjectRelease(service)
    }
}
