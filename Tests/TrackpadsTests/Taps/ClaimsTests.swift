import Testing

import Trackpads

@Suite struct ClaimsTests {
    /// macOS makes presses of one- and two-finger taps, and a two-finger press is its secondary
    /// click.
    @Test func aPressOfOneOrTwoFingersIsNeverClaimed() {
        var claims = Claims(presses: [1, 2, 3])
        #expect(claims.presses == [3])

        claims.presses = [2, 5]
        #expect(claims.presses == [5])
    }

    /// The filter taking a press and the monitor passing on its click read one rule.
    @Test func aCountsPressesAreTakenOnlyWhenItIsClaimed() {
        let claims = Claims(presses: [2, 3])

        #expect(claims.takesPresses(of: 3))
        #expect(!claims.takesPresses(of: 2))
        #expect(!claims.takesPresses(of: 4))
    }

    /// The floor is the press's alone.
    @Test func aScrollClaimHasNoFloor() {
        #expect(Claims(scrolls: [2, 3]).scrolls == [2, 3])
    }
}
