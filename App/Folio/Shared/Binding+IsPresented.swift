import SwiftUI

/// True while there is a value, and clears it on dismissal.
func isPresented<Value>(_ value: Binding<Value?>) -> Binding<Bool> {
    Binding(get: { value.wrappedValue != nil }, set: { if !$0 { value.wrappedValue = nil } })
}
