import SwiftUI

final class LocalBox<Value>: ObservableObject {
    @Published var value: Value

    init(_ value: Value) { self.value = value }
}

/// Trạng thái cục bộ của view, dùng thay @State.
/// Bộ công cụ dòng lệnh trên máy này thiếu plugin macro SwiftUIMacros nên @State của SDK mới không biên dịch được;
/// StateObject vẫn là property wrapper thường nên dựa vào nó.
@propertyWrapper
struct Local<Value>: DynamicProperty {
    @StateObject private var box: LocalBox<Value>

    init(wrappedValue: Value) {
        _box = StateObject(wrappedValue: LocalBox(wrappedValue))
    }

    var wrappedValue: Value {
        get { box.value }
        nonmutating set { box.value = newValue }
    }

    var projectedValue: Binding<Value> {
        Binding(get: { box.value }, set: { box.value = $0 })
    }
}
