import Testing

@MainActor
@Suite struct SidebarTests {
    @Test func nothingBoundIsNotMarked() {
        #expect(Sidebar.Mark.Kind(set: 0, taken: 0) == nil)
    }

    @Test func somethingBoundAndRunningIsTheDot() {
        #expect(Sidebar.Mark.Kind(set: 2, taken: 0) == .set)
    }

    @Test(arguments: [1, 2]) func anyBoundGestureMacOSIsUsingIsTheTriangle(taken: Int) {
        #expect(Sidebar.Mark.Kind(set: 2, taken: taken) == .taken)
    }
}
