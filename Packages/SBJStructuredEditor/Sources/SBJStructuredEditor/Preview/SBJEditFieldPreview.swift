import SBJStructure
import SBJUIVocabulary
#if !os(tvOS) && !os(watchOS)
  #if DEBUG
    import SwiftUI

    /// Standalone-field coverage using the same canonical model as the automatic
    /// structured-editor preview. This intentionally exercises both `Binding<Value>`
    /// and model-aware `root:keyPath:` construction.
    @MainActor
    private struct SBJEditFieldPreviewHost: View {
      @State private var model = SBJStructureSampleModel()
      @State private var fields = StandaloneFields()

      private struct StandaloneFields {
        var sheetTextValue =
          "This string uses the sheet-edit presentation."
        var int8Value: Int8 = 8
        var int16Value: Int16 = 16
        var int32Value: Int32 = 32
        var int64Value: Int64 = 64
        var uintValue: UInt = 1
        var uint8Value: UInt8 = 8
        var uint16Value: UInt16 = 16
        var uint32Value: UInt32 = 32
        var uint64Value: UInt64 = 64
        var floatValue: Float = 2.5
        var cgFloatValue: CGFloat = 1.25
        var decimalValue: Decimal = 12.34
        var dateValue = Date(
          timeIntervalSince1970: 1_700_000_000)
        var urlValue = URL(string: "https://example.com")!
      }

      private var registry: SBJEditorRegistry {
        var registry = SBJEditorRegistry()
        registry.register(SBJStructureSampleRating.self) { label, value, _ in
          HStack {
            Text(label)
            Spacer()
            Stepper(
              value: Binding(
                get: { value.wrappedValue.value },
                set: { value.wrappedValue.value = $0 }
              ),
              in: 0...5
            ) {
              Text(value.wrappedValue.value.formatted())
            }
          }
        }
        return registry
      }

      var body: some View {
        ScrollView {
          VStack(alignment: .leading, spacing: 16) {
            Group {
              Text("Text").font(.headline)
              SBJEditField("String", value: $model.name)
              SBJEditField("Multiline String", value: $model.summary, textStyle: .multiline)
              SBJEditField(
                "Sheet-edit String", value: $fields.sheetTextValue, textStyle: .sheetEdit)
              SBJEditField(
                "Font Family", value: $model.recipeCardFontFamily)
            }

            Group {
              Text("Numbers and Boolean").font(.headline)
              SBJEditField("Bool", value: $model.vegetarian)
              SBJEditField("Int", value: $model.servings, integerRange: 0...100)
              SBJEditField("Int8", value: $fields.int8Value)
              SBJEditField("Int16", value: $fields.int16Value)
              SBJEditField("Int32", value: $fields.int32Value)
              SBJEditField("Int64", value: $fields.int64Value)
              SBJEditField("UInt", value: $fields.uintValue)
              SBJEditField("UInt8", value: $fields.uint8Value)
              SBJEditField("UInt16", value: $fields.uint16Value)
              SBJEditField("UInt32", value: $fields.uint32Value)
              SBJEditField("UInt64", value: $fields.uint64Value)
              SBJEditField("Double", value: $model.nutrition.proteinGrams, numberRange: 0...200)
              SBJEditField("Float", value: $fields.floatValue)
              SBJEditField("CGFloat", value: $fields.cgFloatValue)
              SBJEditField("Decimal", value: $fields.decimalValue)
            }

            Group {
              Text("Foundation and SBJFoundation Leaves").font(.headline)
              SBJEditField("Date", value: $fields.dateValue)
              SBJEditField("URL", value: $fields.urlValue)
              SBJEditField("UUID", value: $model.identifier)
              SBJEditField("Data", value: $model.importFingerprint)
              SBJEditField("Color", value: $model.recipeCardTint, colorSupportsAlpha: false)
              SBJEditField("Unit Value", value: $model.servingVolume)
            }

            Group {
              Text("Recursive Editors").font(.headline)
              SBJEditField("Optional", value: $model.notes)
              SBJEditField("Array", value: $model.ingredients)
              SBJEditField("Set", value: $model.tags)
              SBJEditField("Dictionary", value: $model.substitutions)
              SBJEditField("CaseIterable", value: $model.course)
              SBJEditField("Associated Enum", value: $model.heatSetting)
              SBJEditField("Structured Value", value: $model.nutrition)
            }

            Group {
              Text("Model-aware Fields").font(.headline)
              SBJEditField(root: $model, keyPath: \.summary)
              SBJEditField(root: $model, keyPath: \.servings)
              SBJEditField(root: $model, keyPath: \.importFingerprint)
            }

            Group {
              Text("Registry Override").font(.headline)
              SBJEditField("Custom Value", value: $model.rating, registry: registry)
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding()
        }
      }
    }

    #Preview("SBJEditField — All Supported Types") {
      SBJEditFieldPreviewHost()
        .frame(minWidth: 760, minHeight: 1_000)
    }
  #endif
#endif
