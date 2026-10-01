import Testing

@testable import Trackpads

@Suite struct IdentityTests {
    /// Compared with `isEqual:`, never by object: the stream may hand out a fresh object per event.
    @Test func aFreshObjectForTheSameTouchIsTheSameIdentity() {
        #expect(Identity(StreamObject(1)) == Identity(StreamObject(1)))
        #expect(Identity(StreamObject(1)).hashValue == Identity(StreamObject(1)).hashValue)
    }

    @Test func twoTouchesAreDifferentIdentities() {
        #expect(Identity(StreamObject(1)) != Identity(StreamObject(2)))
    }
}
