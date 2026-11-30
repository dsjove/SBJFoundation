#if !os(watchOS) && canImport(UIKit)
import UIKit

public extension UIImage {
	convenience init?(data: Data?) {
		guard let data else {
			return nil
		}
		self.init(data: data)
	}
}
#endif
