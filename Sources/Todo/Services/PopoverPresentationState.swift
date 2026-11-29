struct PopoverPresentationState {
    private(set) var isOpen = false

    mutating func open() {
        isOpen = true
    }

    mutating func close() {
        isOpen = false
    }

    mutating func toggle() {
        isOpen.toggle()
    }
}
