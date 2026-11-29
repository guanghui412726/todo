import Carbon

private let todoHotKeyID = EventHotKeyID(signature: 0x546F646F, id: 1) // "Todo"

/// Owns the Carbon resources and keeps the callback context alive until the handler is removed.
private final class HotKeyRegistration {
    let handler: @MainActor () -> Void
    var hotKey: EventHotKeyRef?
    var eventHandler: EventHandlerRef?

    init(handler: @escaping @MainActor () -> Void) {
        self.handler = handler
    }

    deinit {
        if let eventHandler { RemoveEventHandler(eventHandler) }
        if let hotKey { UnregisterEventHotKey(hotKey) }
    }
}

@MainActor
final class GlobalShortcutService {
    enum State {
        case stopped, registered, unavailable
    }

    typealias RegisterHotKey = (UInt32, UInt32, UnsafeMutablePointer<EventHotKeyRef?>) -> OSStatus

    private let registerHotKey: RegisterHotKey
    private var registration: HotKeyRegistration?
    private(set) var state: State = .stopped
    var isRegistered: Bool { state == .registered }

    init(registerHotKey: @escaping RegisterHotKey = { key, modifiers, reference in
        RegisterEventHotKey(key, modifiers, todoHotKeyID, GetApplicationEventTarget(), 0, reference)
    }) {
        self.registerHotKey = registerHotKey
    }

    @discardableResult
    func start(handler: @escaping @MainActor () -> Void) -> State {
        stop()
        let registration = HotKeyRegistration(handler: handler)
        let status = registerHotKey(UInt32(kVK_Space), UInt32(cmdKey | shiftKey), &registration.hotKey)
        guard status == noErr, registration.hotKey != nil else {
            state = .unavailable
            return state
        }

        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                      eventKind: UInt32(kEventHotKeyPressed))
        let handlerStatus = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            var id = EventHotKeyID()
            guard let event, let context,
                  GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                    EventParamType(typeEventHotKeyID), nil, MemoryLayout.size(ofValue: id),
                                    nil, &id) == noErr,
                  id.signature == todoHotKeyID.signature, id.id == todoHotKeyID.id else {
                return OSStatus(eventNotHandledErr)
            }
            // The application event target dispatches keyboard events on the main event loop.
            let action = Unmanaged<HotKeyRegistration>.fromOpaque(context).takeUnretainedValue().handler
            MainActor.assumeIsolated { action() }
            return noErr
        }, 1, &eventType, Unmanaged.passUnretained(registration).toOpaque(), &registration.eventHandler)
        guard handlerStatus == noErr else {
            state = .unavailable
            return state
        }

        self.registration = registration
        state = .registered
        return state
    }

    func stop() {
        registration = nil
        state = .stopped
    }
}
