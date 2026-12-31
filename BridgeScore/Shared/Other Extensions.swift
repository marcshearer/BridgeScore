//
//  Other Extensions.swift
// Bridge Score
//
//  Created by Marc Shearer on 01/02/2021.
//

import SwiftUI

#if canImport(UIKit)
#if !widget
class SearchBar : UISearchBar {
    
    required init(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)!
        self.layer.borderWidth = 1
        self.layer.borderColor = self.barTintColor?.cgColor
    }
}

extension UIView {
    
    func absoluteFrame() -> CGRect {
        if let superview = self.superview {
            return superview.convert(self.frame, to: nil)
        } else {
            return CGRect()
        }
    }
    
    @discardableResult func addSubview(_ parent: UIView, constant: CGFloat = 0, anchored attributes: ConstraintAnchor...) -> [NSLayoutConstraint] {
        self.addSubview(parent)
        return Constraint.anchor(view: self, control: parent, constant: constant, attributes: attributes)
    }
    
    @discardableResult func addSubview(_ parent: UIView, constant: CGFloat = 0, anchored attributes: [ConstraintAnchor]?)  -> [NSLayoutConstraint] {
        self.addSubview(parent)
        if let attributes = attributes {
            return Constraint.anchor(view: self, control: parent, constant: constant, attributes: attributes)
        } else {
            return []
        }
    }
    
    @discardableResult func addSubview(_ parent: UIView, leading: CGFloat? = nil, trailing: CGFloat? = nil, top: CGFloat? = nil, bottom: CGFloat? = nil) -> [NSLayoutConstraint] {
        var constraints: [NSLayoutConstraint] = []
        self.addSubview(parent)
        if let leading = leading {
            constraints.append(contentsOf: Constraint.anchor(view: self, control: parent, constant: leading, attributes: .leading))
        }
        if let trailing = trailing {
            constraints.append(contentsOf: Constraint.anchor(view: self, control: parent, constant: trailing, attributes: .trailing))
        }
        if let top = top {
            constraints.append(contentsOf: Constraint.anchor(view: self, control: parent, constant: top, attributes: .top))
        }
        if let bottom = bottom {
            constraints.append(contentsOf: Constraint.anchor(view: self, control: parent, constant: bottom, attributes: .bottom))
        }
        return constraints
    }
    
    public func addShadow(shadowSize: CGSize = CGSize(width: 4.0, height: 4.0), shadowColor: UIColor? = nil, shadowOpacity: CGFloat = 0.2, shadowRadius: CGFloat? = nil) {
        
        let shadowColor = shadowColor ?? UIColor.black
        let shadowRadius = shadowRadius ?? min(shadowSize.width, shadowSize.height) / 2.0
        self.layer.shadowOpacity = Float(shadowOpacity)
        self.layer.shadowOffset = shadowSize
        self.layer.shadowColor = shadowColor.cgColor
        self.layer.shadowRadius = shadowRadius
    }
    
    public func removeShadow() {
        self.layer.shadowOffset = CGSize()
        self.clipsToBounds = false
    }
    
    public func roundCorners(cornerRadius: CGFloat) {
        self.layer.cornerRadius = cornerRadius
        self.clipsToBounds = true
    }
    
    public func roundCorners(cornerRadius: CGFloat, topRounded:Bool = true, bottomRounded: Bool = true) {
        if topRounded || bottomRounded {
            var corners: UIRectCorner = []
            if topRounded && bottomRounded {
                corners = .allCorners
            } else if topRounded {
                corners = [.topLeft, .topRight]
            } else {
                corners = [.bottomLeft, .bottomRight]
            }
            self.roundCorners(cornerRadius: cornerRadius, corners: corners)
        } else {
            self.layer.mask = nil
        }
    }
    
    public func roundCorners(cornerRadius: CGFloat, corners: UIRectCorner) {
        self.layer.mask = nil
        if !corners.isEmpty {
            let layerMask = UIBezierPath(roundedRect: self.frame, byRoundingCorners: corners, cornerRadii: CGSize(width: cornerRadius, height: cornerRadius))
            let layer = CAShapeLayer()
            layer.frame = self.bounds
            layer.path = layerMask.cgPath
            self.layer.mask = layer
        }
    }
    
    public func removeRoundCorners() {
        self.layer.mask = nil
    }
    
    func addGestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, identifier: String) {
        self.addGestureRecognizer(gestureRecognizer)
        gestureRecognizer.name = identifier
    }
    
    func identifyGestureRecognizers(isEnabled: Bool?) -> [String] {
        return identifyViewGestureRecognizers(view: self, isEnabled: isEnabled)
    }
    
    func identifyViewGestureRecognizers(view: UIView, isEnabled: Bool?) -> [String] {
        var results: [String] = []
        if let gestureRecognizers = gestureRecognizers {
            for recognizer in gestureRecognizers {
                if isEnabled == nil || isEnabled == recognizer.isEnabled {
                    results.append(recognizer.name ?? "Unknown")
                }
            }
        }
        for view in subviews {
            results.append(contentsOf: view.identifyViewGestureRecognizers(view: view, isEnabled: isEnabled))
        }
        return results
    }

    func processPressedKeys(_ presses: Set<UIPress>, with event: UIPressesEvent?, allowCharacters: Bool = false, action: (KeyAction, String)->(Bool)) -> Bool {
        for press in presses {
            if let key = press.key {
                var keyAction = KeyAction(keyCode: key.keyCode, modifierFlags: key.modifierFlags)
                    // Look in events for shift-Tab
                if let event = event {
                    for keyPress in event.allPresses.map({$0.key?.keyCode}) {
                        if let keyPress = keyPress {
                            if keyPress == .keyboardTab && key.modifierFlags.contains(.shift){
                                keyAction = .previous
                            }
                        }
                    }
                }
                if keyAction == .other && allowCharacters && key.characters != "" {
                    keyAction = .characters
                }
                if action(keyAction, key.characters) {
                    return true
                }
            }
        }
        return false
    }
}

#endif
#endif
extension CGPoint {
    
    func distance(to point: CGPoint) -> CGFloat {
        return sqrt(pow((self.x - point.x), 2) + pow((self.y - point.y), 2))
    }
    
    func offsetBy(dx: CGFloat = 0.0, dy: CGFloat = 0.0) -> CGPoint {
        return CGPoint(x: self.x + dx, y: self.y + dy)
    }
}

extension CGRect {
    
    var center: CGPoint {
        get {
            return CGPoint(x: self.midX, y: self.midY)
        }
    }

    func offsetBy(dx: CGFloat = 0.0, dy: CGFloat = 0.0) -> CGRect {
        return CGRect(x: self.minX + dx, y: self.minY + dy, width: self.width, height: self.height)
    }
    
    func offsetBy(offset: CGPoint) -> CGRect {
        return CGRect(x: self.minX + offset.x, y: self.minY + offset.y, width: self.width, height: self.height)
    }
    
    func grownBy(dx: CGFloat = 0.0, dy: CGFloat = 0.0) -> CGRect {
        return CGRect(x: self.minX - dx, y: self.minY - dy, width: self.width + (2 * dx), height: self.height + (2 * dy))
    }
    
    func with(height: CGFloat) -> CGRect {
        return CGRect(origin: self.origin, size: CGSize(width: self.width, height: height))
    }
}

extension CGPoint {
    
    static prefix func - (point: CGPoint) -> CGPoint {
        return CGPoint(x: -point.x, y: -point.y)
    }
}

#if canImport(UIKit)
extension UIImage {
    convenience init(color: UIColor, size: CGSize) {
        UIGraphicsBeginImageContextWithOptions(size, false, 1)
        color.set()
        let ctx = UIGraphicsGetCurrentContext()!
        ctx.fill(CGRect(origin: .zero, size: size))
        let image = UIGraphicsGetImageFromCurrentImageContext()!
        UIGraphicsEndImageContext()

        self.init(data: image.pngData()!)!
    }
    
    convenience init?(prefixed name: String) {
        if name.left(7) == "system." {
            self.init(systemName: name.right(name.length-7))
        } else {
            self.init(named: name)
        }
    }
    
    public var asTemplate: UIImage {
        return self.withRenderingMode(UIImage.RenderingMode.alwaysTemplate)
    }
    
    public func crop(to frame: CGRect) -> UIImage? {
        let scaledFrame = CGRect(x: frame.origin.x * self.scale, y: frame.origin.y * self.scale, width: frame.size.width * self.scale, height: frame.size.height * self.scale)
        
        if let coreImage = self.cgImage?.cropping(to: scaledFrame) {
            let croppedImage = UIImage(cgImage: coreImage, scale: self.scale, orientation: self.imageOrientation)
            return croppedImage
        } else {
            return nil
        }
    }
}
#endif

extension Array {
    
    mutating func rotate(by rotations: Int) {
        if rotations == 0 || self.count <= 1 {
            return
        }

       let length = self.count
       let rotations = (length + rotations % length) % length

       let reversed: Array = self.reversed()
       let leftPart: Array = reversed[0..<rotations].reversed()
       let rightPart: Array = reversed[rotations..<length].reversed()
       self = leftPart + rightPart
    }
 
    func element(_ index: Int) -> Element? {
        var result: Element?
        if index >= 0 && index < self.count {
            result = self[index]
        }
        return result
    }
}

extension Dictionary {
    public static func +=(lhs: inout [Key: Value], rhs: [Key: Value]) {
        rhs.forEach({ lhs[$0] = $1})
    }
}

extension AttributedString {
    
    init(_ string: String, color: Color) {
        self.init(string)
        self.foregroundColor = color
    }
    
    public static func + (string: String, attributed: AttributedString) -> AttributedString {
        AttributedString(string) + attributed
    }

    public static func + (attributed: AttributedString, string: String) -> AttributedString {
        attributed + AttributedString(string)
    }

    
}

#if canImport(UIKit)
extension NSAttributedString {
    
    convenience init(_ string: String, color: UIColor? = nil, font: UIFont? = nil) {
        var attributes: [NSAttributedString.Key : Any] = [:]
        
        if let color = color {
            attributes[NSAttributedString.Key.foregroundColor] = color
        }
        if let font = font {
            attributes[NSAttributedString.Key.font] = font
        }
        
        self.init(string: string, attributes: attributes)
    }
    
    public enum MarkdownAttributeType {
        case color
        case big
        case bold
        case italic
        case underline
    }
    
    convenience init(markdown string: String) {
        self.init(markdown: string, font: nil, bigFont: nil, color: nil, map: nil)
    }
    
    convenience init(markdown string: String, font: UIFont? = nil, bigFont: UIFont? = nil, color: UIColor? = nil, underlineColor: UIColor? = nil, map: [String: [MarkdownAttributeType]]? = nil) {
        // let font = font ?? UIFont.systemFont(ofSize: 17)
        let map: [String: [MarkdownAttributeType]] = map ??
                ["@*/": [.color, .bold, .italic],
                 "**" : [.bold],
                 "//" : [.italic],
                 "@@" : [.color],
                 "*/" : [.bold, .italic],
                 "@/" : [.color],
                 "@*" : [.color, .bold],
                 "^^" : [.color, .bold, .big],
                 "__" : [.underline]]
        
        let pointSize = font?.fontDescriptor.pointSize ?? 17
        let baseFont = font ?? UIFont.systemFont(ofSize: 17)
        let bigPointSize = bigFont?.fontDescriptor.pointSize ?? 24
        let color = color ?? UIColor.red
        let tokens = Array(map.keys)
        
        // Build attribute list
        var attributes: [[NSAttributedString.Key : Any]] = []
        for attributeTypes in map.values {
            var attributeDict: [NSAttributedString.Key : Any] = [:]
            
            // Font size, bold, italic
            var size = pointSize
            if attributeTypes.contains(.big) {
                size = bigPointSize
            }
            if attributeTypes.contains(.bold) && attributeTypes.contains(.italic) {
                attributeDict[NSAttributedString.Key.font] = UIFont(descriptor: baseFont.fontDescriptor.withSymbolicTraits([.traitItalic, .traitBold])! , size: size)
            } else if attributeTypes.contains(.bold) {
                attributeDict[NSAttributedString.Key.font] = UIFont.systemFont(ofSize: size, weight: .bold)
            } else if attributeTypes.contains(.italic) {
                attributeDict[NSAttributedString.Key.font] = UIFont.italicSystemFont(ofSize: size)
            } else {
                attributeDict[NSAttributedString.Key.font] = UIFont.systemFont(ofSize: size)
            }
            
            // Color
            if attributeTypes.contains(.color) {
                attributeDict[NSAttributedString.Key.foregroundColor] = color
            }
            
            // Underline
            if attributeTypes.contains(.underline) {
                attributeDict[NSAttributedString.Key.underlineStyle] = [NSUnderlineStyle.thick.rawValue]
                attributeDict[NSAttributedString.Key.underlineColor] = underlineColor ?? UIColor.black
            }
            
            attributes.append(attributeDict)
        }
        self.init(attributedString: NSAttributedString.replace(in: string, font: font, tokens: tokens, with: attributes))
    }
    
    convenience init(imageName: String, color: UIColor? = nil) {
        let image = UIImage(prefixed: imageName)!
        let imageAttachment = NSTextAttachment()
        imageAttachment.image = (color == nil ? image : image.asTemplate)
        let imageString = NSMutableAttributedString(attachment: imageAttachment)
        if let color = color {
            imageString.addAttribute(NSAttributedString.Key.foregroundColor, value: color, range: NSRange(0...imageString.length - 1))
        }
        self.init(attributedString: imageString)
    }
    
    private static func replace(in string: String, font: UIFont? = nil, tokens: [String], with attributes: [[NSAttributedString.Key : Any]], level: Int = 0) -> NSAttributedString {
        var result = NSAttributedString()
        let part = string.components(separatedBy: tokens[level])
        let defaultAttributes: [NSAttributedString.Key:Any] = (font == nil ? [:] : [NSAttributedString.Key.font: UIFont.systemFont(ofSize: font!.fontDescriptor.pointSize)])
        for (index, substring) in part.enumerated() {
            if index % 2 == 0 {
                if level == tokens.count - 1 {
                    result = result + NSAttributedString(string: substring, attributes: defaultAttributes)
                } else {
                    result = result + replace(in: substring, font: font, tokens: tokens, with: attributes, level: level + 1)
                }
            } else {
                result = result + NSAttributedString(string: substring, attributes: attributes[level])
            }
        }
        return result
    }
    
    static func ~= (left: inout NSAttributedString, right: String) {
        left = NSAttributedString(markdown: right)
    }
    
    static func + (left: NSAttributedString, right: NSAttributedString) -> NSAttributedString {
        let result = NSMutableAttributedString()
        result.append(left)
        result.append(right)
        return result
    }
    
    static func + (left: NSAttributedString, right: String) -> NSAttributedString {
        let result = NSMutableAttributedString()
        result.append(left)
        result.append(NSAttributedString(markdown: right))
        return result
    }
    
    static func + (left: String, right: NSAttributedString) -> NSAttributedString {
        let result = NSMutableAttributedString()
        result.append(NSAttributedString(markdown: left))
        result.append(right)
        return result
    }
    
    func labelHeight(width: CGFloat? = nil, font: UIFont? = nil) -> CGFloat {
        let bboNameLabel = UILabel(frame: CGRect(x: 0, y: 0, width: width ?? CGFloat.greatestFiniteMagnitude, height: 1000))
        bboNameLabel.numberOfLines = (width == nil ? 1 : 0)
        if let font = font {
            bboNameLabel.font = font
        }
        bboNameLabel.lineBreakMode = .byWordWrapping
        bboNameLabel.attributedText = self
        bboNameLabel.sizeToFit()
        return bboNameLabel.frame.height
    }

    func labelWidth(height: CGFloat? = nil, font: UIFont? = nil) -> CGFloat {
        let bboNameLabel = UILabel(frame: CGRect(x: 0, y: 0, width: CGFloat.greatestFiniteMagnitude, height: height ?? 30))
        bboNameLabel.numberOfLines = (height == nil ? 1 : 0)
        if let font = font {
            bboNameLabel.font = font
        }
        bboNameLabel.attributedText = self
        bboNameLabel.sizeToFit()
        return bboNameLabel.frame.width
    }
}

extension UIFont {
    
    var bold: UIFont {
        let descriptor = fontDescriptor.withSymbolicTraits(.traitBold)
        return UIFont(descriptor: descriptor!, size: 0)
    }
    
    var italic: UIFont {
        let descriptor = fontDescriptor.withSymbolicTraits(.traitItalic)
        return UIFont(descriptor: descriptor!, size: 0)
    }

}
#endif

extension NSMutableAttributedString {
    
    static func + (left: NSMutableAttributedString, right: NSMutableAttributedString) -> NSMutableAttributedString {
        let result = NSMutableAttributedString()
        result.append(left)
        result.append(right)
        return result
    }
}

extension Float {
    func toString(places: Int, exact: Bool = false) -> String{
        let rounded = Utility.round(self, places: places)
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = places
        formatter.usesGroupingSeparator = false
        if exact {
            formatter.minimumFractionDigits = places
        }
        let number = NSNumber(value: rounded)
        return formatter.string(from: number)!
    }
    
    func rounded(places: Int) -> Float {
        let scalar = Float(pow(10.0, Float(places)))
        return (self * scalar).rounded() / scalar
    }
}

extension Double {
    
    func toString(places: Int, exact: Bool = false) -> String {
        let rounded = self.rounded(places: places)
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = places
        formatter.usesGroupingSeparator = false
        if exact {
            formatter.minimumFractionDigits = places
        }
        let number = NSNumber(value: rounded)
        return formatter.string(from: number)!
    }
    
    func rounded(places: Int) -> Double {
        let scalar = Double(pow(10.0, Double(places)))
        return (self * scalar).rounded() / scalar
    }
    
}

extension Decimal {
    func toString(places: Int) -> String{
        return "\(self)"
    }
}

extension Int {
    var sign: Int {
        return (self == 0 ? 0 : (self > 0 ? 1 : -1))
    }
    
    func toString() -> String {
        return "\(self)"
    }
    
    var ordinal: String? {
        let ordinalFormatter = NumberFormatter()
        ordinalFormatter.numberStyle = .ordinal
        return ordinalFormatter.string(from: NSNumber(value: self))
    }
}

extension View {
        /// Applies the given transform if the given condition evaluates to `true`.
        /// - Parameters:
        ///   - condition: The condition to evaluate.
        ///   - transform: The transform to apply to the source `View`.
        /// - Returns: Either the original `View` or the modified `View` if the condition is `true`.
    @ViewBuilder func `if`<Content: View>(_ condition: @autoclosure () -> Bool, transform: (Self) -> Content) -> some View {
        if condition() {
            transform(self)
        } else {
            self
        }
    }
}

extension Binding where Value == String? {
    var coalesced: Binding<String> {
        Binding<String>(
            get: {self.wrappedValue ?? ""},
            set: { _ in }
        )
    }
}

#if !widget
extension View {
    @discardableResult func forceDismiss() -> Bool {
        let scenes = UIApplication.shared.connectedScenes
        let windowScene = scenes.first { $0.activationState == .foregroundActive } as? UIWindowScene
        windowScene?.windows.first?.rootViewController?.dismiss(animated: true)
        return false
    }
}
#endif

struct PaletteModifier : ViewModifier {
    var color: PaletteColor
    var textType: ThemeTextType = .normal
    var inverse: Bool = false
    var clear: Bool = false
    
    func body(content: Content) -> some View { content
        .background(clear ? .clear : (inverse ? color.textColor(textType) : color.background))
        .foregroundColor(inverse ? color.background  : color.textColor(textType))
    }
}

extension Bool {
    var asTick: String {
        return self ? "✔️" : ""
    }
}

extension View {
    func palette(_ color: ThemeBackgroundColorName, _ textType: ThemeTextType? = .normal, inverse: Bool = false, clear: Bool = false) -> some View {
        self.modifier(PaletteModifier(color: PaletteColor(color), textType: textType ?? .normal, inverse: inverse, clear: clear))
    }
}

fileprivate struct OverlayFullScreenModifier<OverlayContent: View>: ViewModifier {
    @Binding var isPresented: Bool
    let onDismiss: (() -> Void)?
    @ViewBuilder let overlayContent: () -> OverlayContent
    
    func body(content: Content) -> some View {
        content
            .overlay {
                if isPresented {
                    GeometryReader { proxy in
                        let globalOrigin = proxy.frame(in: .global).origin
                        
                        overlayContent()
                            .containerRelativeFrame([.horizontal, .vertical])
                            .frame(alignment: .topLeading)
                            .offset(x: -globalOrigin.x, y: -globalOrigin.y)
                    }
                    .ignoresSafeArea()
                    .zIndex(1)
                    .onDisappear {
                        onDismiss?()
                    }
                }
            }
    }
}

fileprivate struct OverlayFullScreenEnumModifier<OverlayContent: View, EnumType>: ViewModifier {
    @Binding var item: EnumType?
    let onDismiss: (() -> Void)?
    @ViewBuilder let overlayContent: (EnumType?) -> OverlayContent
    
    func body(content: Content) -> some View {
        content
            .overlay {
                if item != nil {
                    GeometryReader { proxy in
                        let globalOrigin = proxy.frame(in: .global).origin
                        
                        overlayContent(item)
                            .containerRelativeFrame([.horizontal, .vertical])
                            .frame(alignment: .topLeading)
                            .offset(x: -globalOrigin.x, y: -globalOrigin.y)
                    }
                    .ignoresSafeArea()
                    .zIndex(1)
                    .onDisappear {
                        onDismiss?()
                    }
                }
            }
    }
}

extension View {
    func overlayFullScreen<Content: View>(
        isPresented: Binding<Bool>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        modifier(
            OverlayFullScreenModifier(
                isPresented: isPresented,
                onDismiss: onDismiss,
                overlayContent: content
            )
        )
    }
    
    func overlayFullScreenEnum<Content: View, EnumType>(
        item: Binding<EnumType?>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (EnumType?) -> Content
    ) -> some View {
        modifier(
            OverlayFullScreenEnumModifier(
                item: item,
                onDismiss: onDismiss,
                overlayContent: content
            )
        )
    }
}

extension NSObject {
    
    class func sort(_ first: NSObject, _ second: NSObject, sortKeys: [(value: String, direction: SortDirection)]) -> Bool {
        // Returns true if the first record is less than the second on the sort criteria
        var sign: [Int: Int] = [:]
        var result = false
        for (index, key) in sortKeys.enumerated() {
            if let firstValue = first.value(forKey: key.value) as? Float, let secondValue = second.value(forKey: key.value) as? Float {
                // Also handles Ints and Bools
                sign[index] = (firstValue == secondValue ? 0 : firstValue < secondValue ? -1 : 1) * (key.direction == .descending ? -1 : 1)
            } else if let firstValue = first.value(forKey: key.value) as? String, let secondValue = second.value(forKey: key.value) as? String {
                sign[index] = (firstValue == secondValue ? 0 : firstValue < secondValue ? -1 : 1) * (key.direction == .descending ? -1 : 1)
            } else {
                fatalError("This type is not supported")
            }
        }
        for index in 0..<sortKeys.count {
            if sign[index] == 0 {
                // Equal - look at next level
            } else if sign[index] ?? 0 > 0 {
                // First > Second - return false
                result = false
                break
            } else {
                // First < Second - return true
                result = true
                break
            }
        }
        return result
    }
}
