import Foundation
import Testing

/// An action's name, as every place that names a stored action in words reads it.
@MainActor
@Suite struct ActionCopyTests {
    @Test func everyKindOfActionIsNamedAsItsRowShowsIt() throws {
        let copy = try #require(KeyCombination("c", .command))
        let unusual = KeyCombination(key: 40, modifiers: [.control, .option, .command])

        #expect(Action.middleClick.name == "Middle Click")
        #expect(Action.press(.mediaKey(.playPause)).name == OfferedActions.offer(for: .press(.mediaKey(.playPause)))?.name)
        #expect(Action.press(.keyCombination(copy)).name == "Copy")
        #expect(Action.press(.keyCombination(unusual)).name == unusual.symbols)
        #expect(Action.press(.modifier(.rightOption)).name == "Right Option")
        #expect(Action.launch(.shortcut(name: "Lights Off")).name == "Lights Off")
        #expect(Action.launch(.app(URL(fileURLWithPath: "/System/Applications/Calculator.app"))).name == "Calculator")
        #expect(Action.launch(.webAddress(URL(string: "https://www.example.com/docs/a")!)).name == "example.com/docs")
    }
}
