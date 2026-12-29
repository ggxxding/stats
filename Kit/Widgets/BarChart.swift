//
//  BarChart.swift
//  Kit
//
//  Created by Serhiy Mytrovtsiy on 26/04/2020.
//  Using Swift 5.0.
//  Running on macOS 10.15.
//
//  Copyright © 2020 Serhiy Mytrovtsiy. All rights reserved.
//

import Cocoa

public struct CombinedBarGroupSpan: Equatable {
    public let range: Range<Int>
    public let style: BarChart.EnclosureStyle
    
    public init(range: Range<Int>, style: BarChart.EnclosureStyle) {
        self.range = range
        self.style = style
    }
}

public final class CombinedBarGroupFrameView: NSView {
    public let style: BarChart.EnclosureStyle
    
    public init(frame: NSRect, style: BarChart.EnclosureStyle) {
        self.style = style
        super.init(frame: frame)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    public override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        
        let borderWidth: CGFloat = 1.0
        let borderOffset: CGFloat = borderWidth / 2
        let outerRadius: CGFloat = 2.5
        let box = NSBezierPath(roundedRect: NSRect(
            x: borderOffset,
            y: borderOffset,
            width: self.bounds.width - (borderOffset * 2),
            height: self.bounds.height - (borderOffset * 2)
        ), xRadius: outerRadius, yRadius: outerRadius)
        box.lineWidth = borderWidth
        
        switch self.style {
        case .box:
            (self.isDarkMode ? NSColor.white : NSColor.black).set()
            box.fill()
            box.stroke()
        case .frame:
            (self.isDarkMode ? NSColor.white : NSColor.black).withAlphaComponent(0.5).set()
            box.stroke()
        }
    }
    
    public override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        self.needsDisplay = true
    }
    
    public override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

public class BarChart: WidgetWrapper {
    public enum EnclosureStyle: Equatable {
        case frame
        case box
    }
    
    public enum GroupPosition: Equatable {
        case alone
        case leading
        case middle
        case trailing
    }
    
    private var labelState: Bool = false
    private var boxState: Bool = true
    private var frameState: Bool = false
    private var groupPositionValue: GroupPosition = .alone
    public var colorState: SColor = .systemAccent
    private var colors: [SColor] = SColor.allCases
    
    private var _value: [[ColorValue]] = [[]]
    private var _pressureLevel: RAMPressure = .normal
    private var _colorZones: colorZones = (0.6, 0.8)
    
    private var boxSettingsView: NSSwitch? = nil
    private var frameSettingsView: NSSwitch? = nil
    
    public var NSLabelCharts: [NSAttributedString] = []
    
    public init(title: String, config: NSDictionary?, preview: Bool = false) {
        var widgetTitle: String = title
        
        if config != nil {
            var configuration = config!
            if let titleFromConfig = config!["Title"] as? String {
                widgetTitle = titleFromConfig
            }
            
            if preview {
                if let previewConfig = config!["Preview"] as? NSDictionary {
                    configuration = previewConfig
                    if let value = configuration["Value"] as? String {
                        self._value = value.split(separator: ",").map{ ([ColorValue(Double($0) ?? 0)]) }
                    }
                }
            }
            
            if let label = configuration["Label"] as? Bool {
                self.labelState = label
            }
            if let box = configuration["Box"] as? Bool {
                self.boxState = box
            }
            if let unsupportedColors = configuration["Unsupported colors"] as? [String] {
                self.colors = self.colors.filter{ !unsupportedColors.contains($0.key) }
            }
            if let color = configuration["Color"] as? String {
                if let defaultColor = self.colors.first(where: { $0.key == color }) {
                    self.colorState = defaultColor
                }
            }
        }
        
        super.init(.barChart, title: widgetTitle, frame: CGRect(
            x: Constants.Widget.margin.x,
            y: Constants.Widget.margin.y,
            width: Constants.Widget.width + (2*Constants.Widget.margin.x),
            height: Constants.Widget.height - (2*Constants.Widget.margin.y)
        ))
        
        self.canDrawConcurrently = true
        
        if !preview {
            self.boxState = Store.shared.bool(key: "\(self.title)_\(self.type.rawValue)_box", defaultValue: self.boxState)
            self.frameState = Store.shared.bool(key: "\(self.title)_\(self.type.rawValue)_frame", defaultValue: self.frameState)
            self.labelState = Store.shared.bool(key: "\(self.title)_\(self.type.rawValue)_label", defaultValue: self.labelState)
            self.colorState = SColor.fromString(Store.shared.string(key: "\(self.title)_\(self.type.rawValue)_color", defaultValue: self.colorState.key))
        }
        
        if preview {
            if self._value.isEmpty {
                self._value = [[ColorValue(0.72)], [ColorValue(0.38)]]
            }
            self.setFrameSize(NSSize(width: 36, height: self.frame.size.height))
            self.invalidateIntrinsicContentSize()
            self.display()
        }
        
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        let stringAttributes = [
            NSAttributedString.Key.font: NSFont.systemFont(ofSize: 7, weight: .regular),
            NSAttributedString.Key.foregroundColor: NSColor.textColor,
            NSAttributedString.Key.paragraphStyle: style
        ]
        
        for char in String(self.title.prefix(3)).uppercased().reversed() {
            let str = NSAttributedString.init(string: "\(char)", attributes: stringAttributes)
            self.NSLabelCharts.append(str)
        }
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    public var groupPosition: GroupPosition {
        self.queue.sync { self.groupPositionValue }
    }
    
    public var mergeEnclosureStyle: EnclosureStyle? {
        self.queue.sync {
            guard self._value.count == 1, !self.labelState else { return nil }
            if self.boxState { return .box }
            if self.frameState { return .frame }
            return nil
        }
    }
    
    public func setGroupPosition(_ position: GroupPosition) {
        let targetWidth: CGFloat? = self.queue.sync {
            guard self.groupPositionValue != position else { return nil }
            self.groupPositionValue = position
            guard !self._value.isEmpty else { return nil }
            return Self.calculatedWidth(
                valueCount: self._value.count,
                labelState: self.labelState,
                boxState: self.boxState,
                frameState: self.frameState,
                groupPosition: position
            )
        }
        guard let newWidth = targetWidth else { return }
        self.shadowSize.width = newWidth
        self.setFrameSize(NSSize(width: newWidth, height: self.frame.size.height))
        self.needsDisplay = true
    }
    
    public static func resolveCombinedGroups(
        activeWidgetsPerModule: [[SWidget]],
        enabled: Bool
    ) -> (positions: [GroupPosition], spans: [CombinedBarGroupSpan]) {
        let moduleCount = activeWidgetsPerModule.count
        var positions = Array(repeating: GroupPosition.alone, count: moduleCount)
        guard enabled, moduleCount >= 2 else { return (positions, []) }
        
        let styles: [EnclosureStyle?] = activeWidgetsPerModule.map { widgets in
            guard widgets.count == 1, let bar = widgets[0].item as? BarChart else { return nil }
            return bar.mergeEnclosureStyle
        }
        
        var spans: [CombinedBarGroupSpan] = []
        var idx = 0
        while idx < moduleCount {
            guard let style = styles[idx] else {
                idx += 1
                continue
            }
            var end = idx + 1
            while end < moduleCount, styles[end] == style {
                end += 1
            }
            if end - idx >= 2 {
                spans.append(CombinedBarGroupSpan(range: idx..<end, style: style))
                positions[idx] = .leading
                if end - idx > 2 {
                    for mid in (idx + 1)..<(end - 1) {
                        positions[mid] = .middle
                    }
                }
                positions[end - 1] = .trailing
            }
            idx = end
        }
        
        return (positions, spans)
    }
    
    private static func calculatedWidth(
        valueCount: Int,
        labelState: Bool,
        boxState: Bool,
        frameState: Bool,
        groupPosition: GroupPosition
    ) -> CGFloat {
        guard valueCount > 0 else { return 0 }
        if valueCount == 1 && !labelState && (boxState || frameState) && groupPosition != .alone {
            switch groupPosition {
            case .leading: return 6
            case .middle: return 5
            case .trailing: return 7
            case .alone: break
            }
        }
        
        var width: CGFloat = Constants.Widget.margin.x * 2
        switch valueCount {
        case 0, 1:
            width += 9
        case 2:
            width += 22
        case 3...4:
            width += 30
        case 5...8:
            width += 40
        case 9...12:
            width += 50
        case 13...16:
            width += 76
        case 17...32:
            width += 84
        default:
            width += 118
        }
        if labelState {
            width += 6.0 + Constants.Widget.spacing
        }
        return width
    }
    
    public override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        
        var value: [[ColorValue]] = []
        var pressureLevel: RAMPressure = .normal
        var colorZones: colorZones = (0.6, 0.8)
        var groupPosition: GroupPosition = .alone
        var labelState: Bool = false
        var boxState: Bool = true
        var frameState: Bool = false
        self.queue.sync {
            value = self._value
            pressureLevel = self._pressureLevel
            colorZones = self._colorZones
            groupPosition = self.groupPositionValue
            labelState = self.labelState
            boxState = self.boxState
            frameState = self.frameState
        }
        
        guard !value.isEmpty else {
            self.setWidth(0)
            return
        }
        
        if value.count == 1 && !labelState && (boxState || frameState) && groupPosition != .alone {
            let groupedWidth = Self.calculatedWidth(
                valueCount: 1,
                labelState: false,
                boxState: boxState,
                frameState: frameState,
                groupPosition: groupPosition
            )
            let innerX: CGFloat = groupPosition == .leading ? 2.0 : 1.0
            self.drawBarSegments(
                segments: value[0],
                innerX: innerX,
                innerY: 2.0,
                innerWidth: 4.0,
                maxInnerHeight: self.frame.size.height - 4.0,
                boxState: boxState,
                pressureLevel: pressureLevel,
                colorZones: colorZones
            )
            self.setWidth(groupedWidth)
            return
        }
        
        var width: CGFloat = Constants.Widget.margin.x*2
        var x: CGFloat = 0
        let lineWidth = 1 / (NSScreen.main?.backingScaleFactor ?? 1)
        let offset = lineWidth / 2
        
        switch value.count {
        case 0, 1:
            width += 9
        case 2:
            width += 22
        case 3...4: // 3,4
            width += 30
        case 5...8: // 5,6,7,8
            width += 40
        case 9...12: // 9..12
            width += 50
        case 13...16: // 13..16
            width += 76
        case 17...32: // 17..32
            width += 84
        default: // > 32
            width += 118
        }
        
        if labelState {
            let letterHeight = self.frame.height / 3
            let letterWidth: CGFloat = 6.0
            
            var yMargin: CGFloat = 0
            for char in self.NSLabelCharts {
                let rect = CGRect(x: x, y: yMargin, width: letterWidth, height: letterHeight)
                char.draw(with: rect)
                yMargin += letterHeight
            }
            
            width += letterWidth + Constants.Widget.spacing
            x = letterWidth + Constants.Widget.spacing
        }
        
        if value.count == 1 {
            self.drawSingleBar(
                segments: value[0],
                x: x,
                boxWidth: width - x - (Constants.Widget.margin.x*2),
                boxState: boxState,
                frameState: frameState,
                pressureLevel: pressureLevel,
                colorZones: colorZones
            )
            self.setWidth(width)
            return
        }
        
        let box = NSBezierPath(roundedRect: NSRect(
            x: x + offset,
            y: offset,
            width: width - x - (offset*2) - (Constants.Widget.margin.x*2),
            height: self.frame.size.height - (offset*2)
        ), xRadius: 2, yRadius: 2)
        
        if boxState {
            (self.isDarkMode ? NSColor.white : NSColor.black).set()
            box.stroke()
            box.fill()
        }
        
        let widthForBarChart = box.bounds.width
        let partitionMargin: CGFloat = 0.5
        let partitionsMargin: CGFloat = (CGFloat(value.count - 1)) * partitionMargin / CGFloat(value.count - 1)
        let partitionWidth: CGFloat = (widthForBarChart / CGFloat(value.count)) - CGFloat(partitionsMargin.isNaN ? 0 : partitionsMargin)
        let maxPartitionHeight: CGFloat = box.bounds.height
        
        x += offset
        for i in 0..<value.count {
            var y = offset
            for a in 0..<value[i].count {
                let partitionValue = value[i][a]
                let partitionHeight = maxPartitionHeight * CGFloat(partitionValue.value)
                let partition = NSBezierPath(rect: NSRect(x: x, y: y, width: partitionWidth, height: partitionHeight))
                
                if partitionValue.color == nil {
                    switch self.colorState {
                    case .systemAccent: NSColor.controlAccentColor.set()
                    case .utilization: partitionValue.value.usageColor(zones: colorZones, reversed: self.title == "Battery").set()
                    case .pressure: pressureLevel.pressureColor().set()
                    case .monochrome:
                        if boxState {
                            (self.isDarkMode ? NSColor.black : NSColor.white).set()
                        } else {
                            (self.isDarkMode ? NSColor.white : NSColor.black).set()
                        }
                    default: (self.colorState.additional as? NSColor ?? .controlAccentColor).set()
                    }
                } else {
                    partitionValue.color?.set()
                }
                
                partition.fill()
                partition.close()
                
                y += partitionHeight
            }
            
            x += partitionWidth + partitionMargin
        }
        
        if boxState || frameState {
            (self.isDarkMode ? NSColor.white : NSColor.black).set()
            box.lineWidth = lineWidth
            box.stroke()
        }
        
        self.setWidth(width)
    }
    
    private func resolveBarColor(_ partitionValue: ColorValue, boxState: Bool, pressureLevel: RAMPressure, colorZones: colorZones) -> NSColor {
        if let color = partitionValue.color {
            return color
        }
        switch self.colorState {
        case .systemAccent:
            return NSColor.controlAccentColor
        case .utilization:
            return partitionValue.value.usageColor(zones: colorZones, reversed: self.title == "Battery")
        case .pressure:
            return pressureLevel.pressureColor()
        case .monochrome:
            if boxState {
                return self.isDarkMode ? NSColor.black : NSColor.white
            }
            return self.isDarkMode ? NSColor.white : NSColor.black
        default:
            return self.colorState.additional as? NSColor ?? .controlAccentColor
        }
    }
    
    private func drawBarSegments(
        segments: [ColorValue],
        innerX: CGFloat,
        innerY: CGFloat,
        innerWidth: CGFloat,
        maxInnerHeight: CGFloat,
        boxState: Bool,
        pressureLevel: RAMPressure,
        colorZones: colorZones
    ) {
        guard innerWidth > 0, maxInnerHeight > 0, !segments.isEmpty else { return }
        
        let rawTotal = segments.reduce(0.0) { $0 + max(0.0, $1.value) }
        let clampedTotal = min(1.0, rawTotal)
        let filledHeight = max(1.0, maxInnerHeight * CGFloat(clampedTotal))
        let barRadius = min(1.0, filledHeight / 2)
        
        guard let ctx = NSGraphicsContext.current else { return }
        ctx.saveGraphicsState()
        let clipPath = NSBezierPath(
            roundedRect: NSRect(x: innerX, y: innerY, width: innerWidth, height: filledHeight),
            xRadius: barRadius,
            yRadius: barRadius
        )
        clipPath.addClip()
        
        if rawTotal <= 0 {
            self.resolveBarColor(segments[0], boxState: boxState, pressureLevel: pressureLevel, colorZones: colorZones).set()
            NSBezierPath(rect: NSRect(x: innerX, y: innerY, width: innerWidth, height: filledHeight)).fill()
        } else {
            let activeSegments = segments.filter { $0.value > 0 }
            var currentY = innerY
            for (idx, seg) in activeSegments.enumerated() {
                let segHeight = (idx == activeSegments.count - 1)
                    ? (innerY + filledHeight - currentY)
                    : (filledHeight * CGFloat(seg.value / rawTotal))
                self.resolveBarColor(seg, boxState: boxState, pressureLevel: pressureLevel, colorZones: colorZones).set()
                NSBezierPath(rect: NSRect(x: innerX, y: currentY, width: innerWidth, height: max(0, segHeight))).fill()
                currentY += segHeight
            }
        }
        
        ctx.restoreGraphicsState()
    }
    
    private func drawSingleBar(
        segments: [ColorValue],
        x: CGFloat,
        boxWidth: CGFloat,
        boxState: Bool,
        frameState: Bool,
        pressureLevel: RAMPressure,
        colorZones: colorZones
    ) {
        let boxHeight = self.frame.size.height
        let borderWidth: CGFloat = 1.0
        let borderOffset: CGFloat = borderWidth / 2
        let outerRadius: CGFloat = 2.5
        let box = NSBezierPath(roundedRect: NSRect(
            x: x + borderOffset,
            y: borderOffset,
            width: boxWidth - (borderOffset * 2),
            height: boxHeight - (borderOffset * 2)
        ), xRadius: outerRadius, yRadius: outerRadius)
        
        if boxState {
            (self.isDarkMode ? NSColor.white : NSColor.black).set()
            box.lineWidth = borderWidth
            box.fill()
            box.stroke()
        }
        
        let inset: CGFloat = (boxState || frameState) ? 2.0 : 0.0
        self.drawBarSegments(
            segments: segments,
            innerX: x + inset,
            innerY: inset,
            innerWidth: boxWidth - (inset * 2),
            maxInnerHeight: boxHeight - (inset * 2),
            boxState: boxState,
            pressureLevel: pressureLevel,
            colorZones: colorZones
        )
        
        if frameState && !boxState {
            (self.isDarkMode ? NSColor.white : NSColor.black).withAlphaComponent(0.5).set()
            box.lineWidth = borderWidth
            box.stroke()
        }
    }
    
    private func notifyLayoutChange() {
        DispatchQueue.main.async { [weak self] in
            self?.widthHandler?()
        }
    }
    
    public func setValue(_ newValue: [[ColorValue]]) {
        let (updated, singleColumnChanged) = self.queue.sync { () -> (Bool, Bool) in
            let tolerance: CGFloat = 0.01
            let isDifferent = self._value.count != newValue.count || zip(self._value, newValue).contains { row1, row2 in
                row1.count != row2.count || zip(row1, row2).contains { val1, val2 in
                    abs(val1.value - val2.value) > tolerance || val1.color != val2.color
                }
            }
            guard isDifferent else { return (false, false) }
            let singleColChanged = (self._value.count == 1) != (newValue.count == 1)
            self._value = newValue
            return (true, singleColChanged)
        }
        if updated {
            self.redraw()
            if singleColumnChanged {
                self.notifyLayoutChange()
            }
        }
    }
    
    public func setPressure(_ newPressureLevel: RAMPressure) {
        let updated = self.queue.sync { () -> Bool in
            guard self._pressureLevel != newPressureLevel else { return false }
            self._pressureLevel = newPressureLevel
            return true
        }
        if updated {
            self.redraw()
        }
    }
    
    public func setColorZones(_ newColorZones: colorZones) {
        let updated = self.queue.sync { () -> Bool in
            guard self._colorZones != newColorZones else { return false }
            self._colorZones = newColorZones
            return true
        }
        if updated {
            self.redraw()
        }
    }
    
    // MARK: - Settings
    
    public override func settings() -> NSView {
        let view = SettingsContainerView()
        
        let box = self.switchView(
            action: #selector(self.toggleBox),
            state: self.boxState
        )
        self.boxSettingsView = box
        let frame = self.switchView(
            action: #selector(self.toggleFrame),
            state: self.frameState
        )
        self.frameSettingsView = frame
        
        view.addArrangedSubview(PreferencesSection([
            PreferencesRow(localizedString("Label"), component: self.switchView(
                action: #selector(self.toggleLabel),
                state: self.labelState
            )),
            PreferencesRow(localizedString("Color"), component: self.colorSelectView(
                action: #selector(self.toggleColor),
                items: self.colors,
                selected: self.colorState.key
            )),
            PreferencesRow(localizedString("Box"), component: box),
            PreferencesRow(localizedString("Frame"), component: frame)
        ]))
        
        return view
    }
    
    @objc private func toggleLabel(_ sender: NSControl) {
        let state = controlState(sender)
        self.queue.sync {
            self.labelState = state
        }
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_label", value: state)
        self.redraw()
        self.notifyLayoutChange()
    }
    
    @objc private func toggleBox(_ sender: NSControl) {
        let state = controlState(sender)
        let hadFrame = self.queue.sync { () -> Bool in
            self.boxState = state
            if self.frameState {
                self.frameState = false
                return true
            }
            return false
        }
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_box", value: state)
        
        if hadFrame {
            self.frameSettingsView?.state = .off
            Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_frame", value: false)
        }
        
        self.redraw()
        self.notifyLayoutChange()
    }
    
    @objc private func toggleFrame(_ sender: NSControl) {
        let state = controlState(sender)
        let hadBox = self.queue.sync { () -> Bool in
            self.frameState = state
            if self.boxState {
                self.boxState = false
                return true
            }
            return false
        }
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_frame", value: state)
        
        if hadBox {
            self.boxSettingsView?.state = .off
            Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_box", value: false)
        }
        
        self.redraw()
        self.notifyLayoutChange()
    }
    
    @objc private func toggleColor(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String else { return }
        self.colorState = SColor.fromString(key, defaultValue: self.colorState)
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_color", value: self.colorState.key)
        self.redraw()
    }
}
