#if DEBUG
import Foundation
import SBJLocalization

@SBJStructureExtension
extension SBJStructureSampleModel {
    public static let scaleRecipeNomenclature = SBJNomenclature(
        title: "Scale recipe", summary: "Change the serving count and proportionally adjust ingredient quantities.",
        details: "The recipe's existing ingredients and units are retained. Quantities and servings change together.", aliases: ["resize recipe"],
        children: ["count": .init(title: "Target servings", summary: "The desired number of servings, from 1 through 24.")])
    public static let projectedPreparationMinutesNomenclature = SBJNomenclature(title: "Projected preparation time", aliases: ["batch preparation"])
    public static let projectedCookingTimeNomenclature = SBJNomenclature(title: "Projected cooking time", summary: "Total cooking time for sequential batches.")

    public func projectedCookingTime(batches: Int) -> Int? {
        guard batches > 0 else { return nil }
        let result = cookingMinutes.multipliedReportingOverflow(by: batches)
        return result.overflow ? nil : result.partialValue
    }
    public static let garnishNomenclature = SBJNomenclature(title: "Finishing ingredient", aliases: ["Garnish", "Topping"])

    public static let cookingMethodNomenclature = #SBJAutoNomenclature(summary: "Choose automatic cooking or configure a complete cooking stage.", details: "The active case determines which parameters are available. Timed cooking includes a stage and a duration.")

	public static let courseNomenclature = #SBJAutoNomenclature(summary: "The course where this recipe is normally served."
    )

    public static let servingsNomenclature = #SBJAutoNomenclature(summary: "The number of portions the recipe is intended to make.",
		details: "The structural constraint is 1 through 24. The editor uses that domain knowledge to keep this numeric field compact without fixing it to one point size.",
		accessibilityLabel: "Recipe servings",
		accessibilityHint: "Enter the number of portions this recipe makes"
	)

	public static let lastMadeNomenclature = #SBJAutoNomenclature(summary: "Optional date of the most recent preparation.",
		details: "The system date editor follows the user's locale and calendar preferences."
	)

	public static let customPreparationMetadata = SBJNomenclature(
		summary: "Time spent preparing ingredients before cooking."
	)

	public static func propertyNomenclature<Value>(for keyPath: KeyPath<SBJStructureSampleModel, Value>) -> SBJNomenclature? {
		if keyPath == \SBJStructureSampleModel.preparationMinutes {
			return SBJNomenclatureResolver.resolve(customPreparationMetadata, for: Value.self)
		}
		return SBJNomenclatureResolver.resolve(_extensionNomenclature(for: keyPath), for: Value.self)
	}
}

#endif
