import Recognition

/// One contact as the engine would hold it, all on the same spot of a `Size.anyTrackpad`.
enum Contacts {
    static func down(_ id: Int, on trackpad: Int = 1) -> Contact {
        contact(id, on: trackpad, lifted: nil)
    }

    static func lifted(_ id: Int, on trackpad: Int = 1) -> Contact {
        contact(id, on: trackpad, lifted: 0.05)
    }

    private static func contact(_ id: Int, on trackpad: Int, lifted: Instant?) -> Contact {
        let position = Position(x: 10, y: 10)
        return Contact(
            id: id, trackpad: TrackpadNumber(value: trackpad), size: .anyTrackpad,
            origin: position, position: position, landed: 0, lifted: lifted, travel: 0)
    }
}
