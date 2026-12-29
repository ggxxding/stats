//
//  Kit.swift
//  Tests
//
//  Created by Serhiy Mytrovtsiy on 04/07/2026.
//  Using Swift 6.0.
//  Running on macOS 26.5.
//
//  Copyright © 2026 Serhiy Mytrovtsiy. All rights reserved.
//

import XCTest
import Kit

class KitTests: XCTestCase {
    func testIsNewestVersion_release() throws {
        XCTAssertFalse(isNewestVersion(currentVersion: "v2.11.0", latestVersion: "v2.11.0"))
        XCTAssertTrue(isNewestVersion(currentVersion: "v2.11.0", latestVersion: "v2.11.1"))
        XCTAssertFalse(isNewestVersion(currentVersion: "v2.11.1", latestVersion: "v2.11.0"))
        XCTAssertTrue(isNewestVersion(currentVersion: "v2.11.0", latestVersion: "v2.12.0"))
        XCTAssertFalse(isNewestVersion(currentVersion: "v2.12.0", latestVersion: "v2.11.5"))
        XCTAssertTrue(isNewestVersion(currentVersion: "v2.11.0", latestVersion: "v3.0.0"))
        XCTAssertFalse(isNewestVersion(currentVersion: "v3.0.0", latestVersion: "v2.99.99"))
    }
    
    func testIsNewestVersion_beta() throws {
        XCTAssertFalse(isNewestVersion(currentVersion: "v2.11.0-beta1", latestVersion: "v2.11.0-beta1"))
        XCTAssertFalse(isNewestVersion(currentVersion: "v2.11.0-beta2", latestVersion: "v2.11.0-beta1"))
        XCTAssertTrue(isNewestVersion(currentVersion: "v2.11.0-beta1", latestVersion: "v2.11.0-beta2"))
        XCTAssertTrue(isNewestVersion(currentVersion: "v2.11.0-beta1", latestVersion: "v2.11.0"))
        XCTAssertFalse(isNewestVersion(currentVersion: "v2.11.0-beta1", latestVersion: "v2.10.9"))
        XCTAssertFalse(isNewestVersion(currentVersion: "v2.11.0", latestVersion: "v2.11.1-beta1"))
        XCTAssertTrue(isNewestVersion(currentVersion: "v2.11.0-beta1", latestVersion: "v2.11.1-beta1"))
    }
    
    func testIsNewestVersion_malformed() throws {
        XCTAssertFalse(isNewestVersion(currentVersion: "v3", latestVersion: "v3.0.0"))
        XCTAssertTrue(isNewestVersion(currentVersion: "v3", latestVersion: "v3.0.1"))
        XCTAssertFalse(isNewestVersion(currentVersion: "v3.0", latestVersion: "v3.0.0"))
        XCTAssertFalse(isNewestVersion(currentVersion: "", latestVersion: ""))
    }
    
    func testProcessList_truncatedUTF8() throws {
        let arguments = ["42 龙猫云-官\\346\\226 12.5\n43 Usługa 10.0\n"]
        XCTAssertNil(process(path: "/usr/bin/printf", arguments: arguments))
        let output = processList(path: "/usr/bin/printf", arguments: arguments)
        XCTAssertEqual(output, "42 龙猫云-官\u{FFFD} 12.5\n43 Usługa 10.0\n")
    }
    
    func testProcessList_truncatedUTF8WithTimeout() throws {
        let arguments = ["龙猫云-官\\346\\226.42,100,200\nSafari.43,300,400\n"]
        XCTAssertNil(process(path: "/usr/bin/printf", arguments: arguments, timeout: 5))
        let output = processList(path: "/usr/bin/printf", arguments: arguments, timeout: 5)
        XCTAssertEqual(output, "龙猫云-官\u{FFFD}.42,100,200\nSafari.43,300,400\n")
    }
    
    func testProcess_emptyOutput() throws {
        XCTAssertNil(process(path: "/usr/bin/printf", arguments: [""]))
        XCTAssertNil(processList(path: "/usr/bin/printf", arguments: [""]))
        XCTAssertNil(process(path: "/usr/bin/printf", arguments: [""], timeout: 5))
        XCTAssertNil(processList(path: "/usr/bin/printf", arguments: [""], timeout: 5))
    }
    
    func testProcess_closesOutputPipes() throws {
        func pipeCount() -> Int {
            var info = stat()
            return (0..<getdtablesize()).count { fd in
                fstat(fd, &info) == 0 && (info.st_mode & S_IFMT) == S_IFIFO
            }
        }
        
        let before = pipeCount()
        let iterations = 10
        for _ in 0..<iterations {
            XCTAssertEqual(process(path: "/usr/bin/printf", arguments: ["ok"]), "ok")
            XCTAssertNil(processList(path: "/usr/bin/printf", arguments: [""]))
            XCTAssertNil(process(path: "/nonexistent", arguments: []))
        }
        // Other readers in the test host can open pipes during the loop.
        XCTAssertLessThan(pipeCount() - before, iterations)
    }
    
    func testProcess_environment() throws {
        let environment = ["STATS_TEST": "Usługa"]
        XCTAssertEqual(process(path: "/usr/bin/printenv", arguments: ["STATS_TEST"], environment: environment, timeout: 5), "Usługa\n")
    }
    
    func testProcessList_timeout() throws {
        let arguments = ["-c", "printf partial && exec /bin/sleep 5"]
        XCTAssertNil(processList(path: "/bin/sh", arguments: arguments, timeout: 1))
    }
    
    func testUnitsGetReadableSpeed_byte() throws {
        XCTAssertEqual(Units(bytes: 0).getReadableSpeed(base: .byte), "0 KB/s")
        XCTAssertEqual(Units(bytes: 999).getReadableSpeed(base: .byte), "0 KB/s")
        XCTAssertEqual(Units(bytes: 1_000).getReadableSpeed(base: .byte), "1 KB/s")
        XCTAssertEqual(Units(bytes: 500_000).getReadableSpeed(base: .byte), "500 KB/s")
        XCTAssertEqual(Units(bytes: 2_500_000).getReadableSpeed(base: .byte), "2.5 MB/s")
        XCTAssertEqual(Units(bytes: 150_000_000).getReadableSpeed(base: .byte), "150 MB/s")
        XCTAssertEqual(Units(bytes: 2_000_000_000).getReadableSpeed(base: .byte), "2.0 GB/s")
        XCTAssertEqual(Units(bytes: 150_000_000_000).getReadableSpeed(base: .byte), "150 GB/s")
        XCTAssertEqual(Units(bytes: 2_000_000_000_000).getReadableSpeed(base: .byte), "2.0 TB/s")
        XCTAssertEqual(Units(bytes: 150_000_000_000_000).getReadableSpeed(base: .byte), "150 TB/s")
        XCTAssertEqual(Units(bytes: -5).getReadableSpeed(base: .byte), "0 KB/s")
    }
    
    func testUnitsGetReadableSpeed_fourCharCapAndBoundaries() throws {
        // K -> M boundary (999.5 KB/s promotes to 1.0 MB/s instead of 1000 KB/s)
        XCTAssertEqual(Units(bytes: 999_499).getReadableSpeed(base: .byte), "999 KB/s")
        XCTAssertEqual(Units(bytes: 999_500).getReadableSpeed(base: .byte), "1.0 MB/s")
        XCTAssertEqual(Units(bytes: 999_999).getReadableSpeed(base: .byte), "1.0 MB/s")
        
        // M 1-decimal -> integer boundary (99.95 MB/s promotes to 100 MB/s instead of 100.0 MB/s)
        XCTAssertEqual(Units(bytes: 99_949_999).getReadableSpeed(base: .byte), "99.9 MB/s")
        XCTAssertEqual(Units(bytes: 99_950_000).getReadableSpeed(base: .byte), "100 MB/s")
        
        // M -> G and G 1-decimal -> integer boundaries
        XCTAssertEqual(Units(bytes: 999_499_999).getReadableSpeed(base: .byte), "999 MB/s")
        XCTAssertEqual(Units(bytes: 999_500_000).getReadableSpeed(base: .byte), "1.0 GB/s")
        XCTAssertEqual(Units(bytes: 99_949_999_999).getReadableSpeed(base: .byte), "99.9 GB/s")
        XCTAssertEqual(Units(bytes: 99_950_000_000).getReadableSpeed(base: .byte), "100 GB/s")
        XCTAssertEqual(Units(bytes: 999_499_999_999).getReadableSpeed(base: .byte), "999 GB/s")
        
        // G -> T, T 1-decimal -> integer, and >= 999.5 T cap
        XCTAssertEqual(Units(bytes: 999_500_000_000).getReadableSpeed(base: .byte), "1.0 TB/s")
        XCTAssertEqual(Units(bytes: 99_949_999_999_999).getReadableSpeed(base: .byte), "99.9 TB/s")
        XCTAssertEqual(Units(bytes: 99_950_000_000_000).getReadableSpeed(base: .byte), "100 TB/s")
        XCTAssertEqual(Units(bytes: 999_499_999_999_999).getReadableSpeed(base: .byte), "999 TB/s")
        XCTAssertEqual(Units(bytes: 999_500_000_000_000).getReadableSpeed(base: .byte), "999 TB/s")
        XCTAssertEqual(Units(bytes: Int64.max).getReadableSpeed(base: .byte), "999 TB/s")
        XCTAssertEqual(Units(bytes: Int64.max).getReadableSpeed(base: .bit, shortUnits: true), "999 t")
        
        let sampleBytes: [Int64] = [
            -100, 0, 999, 1_000, 999_499, 999_500, 44_400_000, 99_949_999, 99_950_000,
            444_000_000, 999_499_999, 999_500_000, 44_400_000_000, 99_949_999_999,
            99_950_000_000, 444_400_000_000, 999_500_000_000, 99_950_000_000_000,
            999_500_000_000_000, Int64.max
        ]
        for b in sampleBytes {
            for base in [DataSizeBase.byte, .bit] {
                let numStr = Units(bytes: b).getReadableTuple(base: base).0
                XCTAssertLessThanOrEqual(numStr.count, 4, "Expected <= 4 chars for bytes=\(b), base=\(base), got \(numStr)")
            }
        }
    }
    
    func testUnitsGetReadableSpeed_bit() throws {
        XCTAssertEqual(Units(bytes: 100).getReadableSpeed(base: .bit), "0 Kb/s")
        XCTAssertEqual(Units(bytes: 50_000).getReadableSpeed(base: .bit), "400 Kb/s")
        XCTAssertEqual(Units(bytes: 500_000).getReadableSpeed(base: .bit), "4.0 Mb/s")
        XCTAssertEqual(Units(bytes: 200_000_000).getReadableSpeed(base: .bit), "1.6 Gb/s")
        XCTAssertEqual(Units(bytes: 200_000_000_000).getReadableSpeed(base: .bit), "1.6 Tb/s")
    }
    
    func testUnitsGetReadableSpeed_fixedUnit() throws {
        XCTAssertEqual(Units(bytes: 500_000).getReadableSpeed(base: .byte, unit: "KB"), "500.00 KB/s")
        XCTAssertEqual(Units(bytes: 500_000).getReadableSpeed(base: .byte, unit: "MB"), "0.50 MB/s")
        XCTAssertEqual(Units(bytes: 500_000).getReadableSpeed(base: .bit, unit: "MB"), "4.00 Mb/s")
        XCTAssertEqual(Units(bytes: 1_250_000_000).getReadableSpeed(base: .byte, unit: "GB"), "1.25 GB/s")
        XCTAssertEqual(Units(bytes: 1_250_000_000_000).getReadableSpeed(base: .byte, unit: "TB"), "1.25 TB/s")
    }
    
    func testUnitsGetReadableSpeed_fixedUnitZero() throws {
        for unit in ["KB", "MB", "GB", "TB"] {
            for base in [DataSizeBase.byte, .bit] {
                XCTAssertEqual(Units(bytes: 0).getReadableSpeed(base: base, unit: unit, omitUnits: true), "0.00")
                XCTAssertEqual(Units(bytes: 1).getReadableSpeed(base: base, unit: unit, omitUnits: true), base == .bit && unit == "KB" ? "0.01" : "0.00")
            }
        }
    }
    
    func testUnitsGetReadableSpeed_fixedUnitPrecision() throws {
        XCTAssertEqual(Units(bytes: 4_900).getReadableSpeed(unit: "MB"), "0.00 MB/s")
        XCTAssertEqual(Units(bytes: 5_100).getReadableSpeed(unit: "MB"), "0.01 MB/s")
        XCTAssertEqual(Units(bytes: 10_000).getReadableSpeed(unit: "MB"), "0.01 MB/s")
        XCTAssertEqual(Units(bytes: 350_000).getReadableSpeed(unit: "MB"), "0.35 MB/s")
        XCTAssertEqual(Units(bytes: 1_260_000).getReadableSpeed(unit: "MB"), "1.26 MB/s")
        XCTAssertEqual(Units(bytes: 9_999_000).getReadableSpeed(unit: "MB"), "10.00 MB/s")
        XCTAssertEqual(Units(bytes: 12_340_000).getReadableSpeed(unit: "MB"), "12.34 MB/s")
        XCTAssertEqual(Units(bytes: 99_999_000).getReadableSpeed(unit: "MB"), "100.00 MB/s")
        XCTAssertEqual(Units(bytes: 123_450_000).getReadableSpeed(unit: "MB"), "123.45 MB/s")
        XCTAssertEqual(Units(bytes: 1_000_000_000).getReadableSpeed(unit: "KB"), "1000000.00 KB/s")
    }
    
    func testUnitsGetReadableSpeed_shortUnits() throws {
        XCTAssertEqual(Units(bytes: 0).getReadableSpeed(base: .byte, shortUnits: true), "0 K")
        XCTAssertEqual(Units(bytes: 1_000).getReadableSpeed(base: .byte, shortUnits: true), "1 K")
        XCTAssertEqual(Units(bytes: 27_000).getReadableSpeed(base: .byte, shortUnits: true), "27 K")
        XCTAssertEqual(Units(bytes: 3_700_000).getReadableSpeed(base: .byte, shortUnits: true), "3.7 M")
        XCTAssertEqual(Units(bytes: 150_000_000).getReadableSpeed(base: .byte, shortUnits: true), "150 M")
        XCTAssertEqual(Units(bytes: 2_000_000_000).getReadableSpeed(base: .byte, shortUnits: true), "2.0 G")
        XCTAssertEqual(Units(bytes: 2_000_000_000_000).getReadableSpeed(base: .byte, shortUnits: true), "2.0 T")
        
        XCTAssertEqual(Units(bytes: 100).getReadableSpeed(base: .bit, shortUnits: true), "0 k")
        XCTAssertEqual(Units(bytes: 50_000).getReadableSpeed(base: .bit, shortUnits: true), "400 k")
        XCTAssertEqual(Units(bytes: 500_000).getReadableSpeed(base: .bit, shortUnits: true), "4.0 m")
        XCTAssertEqual(Units(bytes: 200_000_000).getReadableSpeed(base: .bit, shortUnits: true), "1.6 g")
        XCTAssertEqual(Units(bytes: 200_000_000_000).getReadableSpeed(base: .bit, shortUnits: true), "1.6 t")
        
        XCTAssertEqual(Units(bytes: 500_000).getReadableSpeed(base: .byte, unit: "MB", shortUnits: true), "0.50 M")
        XCTAssertEqual(Units(bytes: 500_000).getReadableSpeed(base: .bit, unit: "MB", shortUnits: true), "4.00 m")
        XCTAssertEqual(Units(bytes: 500_000).getReadableSpeed(base: .byte, omitUnits: true, shortUnits: true), "500")
    }
    
    func testSpeedWidgetOptimizedRowWidths() throws {
        let title = "UnitTestSpeedRowWidth"
        defer {
            Store.shared.remove("\(title)_speed_value")
            Store.shared.remove("\(title)_speed_icon")
            Store.shared.remove("\(title)_speed_mode")
            Store.shared.remove("\(title)_speed_units")
            Store.shared.remove("\(title)_speed_displayValue")
        }
        Store.shared.set(key: "\(title)_speed_value", value: true)
        Store.shared.set(key: "\(title)_speed_icon", value: "dots")
        Store.shared.set(key: "\(title)_speed_displayValue", value: "oi")
        
        // Two-row widths with dots (iconSlotWidth = 9) + rowWidth (21 / 32 / 45)
        Store.shared.set(key: "\(title)_speed_mode", value: "twoRows")
        for (unit, expectedRowWidth) in [("none", CGFloat(21)), ("short", CGFloat(32)), ("full", CGFloat(45))] {
            Store.shared.set(key: "\(title)_speed_units", value: unit)
            let w = SpeedWidget(title: title, config: nil, preview: false)
            w.setValue(input: 44_400_000, output: 444_000_000)
            _ = w.dataWithPDF(inside: w.bounds)
            XCTAssertEqual(w.shadowSize.width, 9 + expectedRowWidth)
        }
        
        // One-row single-item widths with dots (8 + 2 = 10) + rowWidth (26 / 38 / 55)
        Store.shared.set(key: "\(title)_speed_mode", value: "oneRow")
        Store.shared.set(key: "\(title)_speed_displayValue", value: "i")
        for (unit, expectedRowWidth) in [("none", CGFloat(26)), ("short", CGFloat(38)), ("full", CGFloat(55))] {
            Store.shared.set(key: "\(title)_speed_units", value: unit)
            let w = SpeedWidget(title: title, config: nil, preview: false)
            w.setValue(input: 44_400_000, output: 0)
            _ = w.dataWithPDF(inside: w.bounds)
            XCTAssertEqual(w.shadowSize.width, 10 + expectedRowWidth)
        }
    }
    
    func testBarChartWidth_singleVsMultiColumn() throws {
        let single = BarChart(title: "RAM", config: nil, preview: false)
        single.setValue([[ColorValue(0.35)]])
        _ = single.dataWithPDF(inside: single.bounds)
        XCTAssertEqual(single.shadowSize.width, 9)
        
        let multi = BarChart(title: "CPU", config: nil, preview: false)
        multi.setValue([[ColorValue(0.3)], [ColorValue(0.5)]])
        _ = multi.dataWithPDF(inside: multi.bounds)
        XCTAssertEqual(multi.shadowSize.width, 22)
    }
    
    func testStackWidgetCompactTwoRowsAndMultiColumn() throws {
        let singleCol = StackWidget(title: "Sensors", config: ["Preview": ["Values": "45°,41°"]], preview: true)
        _ = singleCol.dataWithPDF(inside: singleCol.bounds)
        XCTAssertEqual(singleCol.shadowSize.width, 17)
        
        let twoCols = StackWidget(title: "Sensors", config: ["Preview": ["Values": "2 K,4 K,45°,41°"]], preview: true)
        _ = twoCols.dataWithPDF(inside: twoCols.bounds)
        XCTAssertEqual(twoCols.shadowSize.width, 17 + Constants.Widget.spacing + 17)
        
        let parent = NSView(frame: NSRect(x: 0, y: 0, width: 20, height: 22))
        parent.addSubview(singleCol)
        let rep = try XCTUnwrap(parent.bitmapImageRepForCachingDisplay(in: parent.bounds))
        parent.cacheDisplay(in: parent.bounds, to: rep)
        // Midline of 22pt menu bar is y=11pt; in bitmap coordinates (top=0) verify clear middle gap
        let scale = CGFloat(rep.pixelsHigh) / parent.bounds.height
        let midPixelY = Int((parent.bounds.height / 2) * scale)
        var midMaxAlpha: CGFloat = 0
        for px in 0..<rep.pixelsWide {
            midMaxAlpha = max(midMaxAlpha, rep.colorAt(x: px, y: midPixelY)?.alphaComponent ?? 0)
        }
        XCTAssertEqual(midMaxAlpha, 0, accuracy: 0.05)
    }
    
    func testSpeedWidgetTwoRowDotsAndArrowsLayout() throws {
        let dotsTitle = "UnitTestSpeedDots"
        defer {
            Store.shared.remove("\(dotsTitle)_speed_value")
            Store.shared.remove("\(dotsTitle)_speed_icon")
            Store.shared.remove("\(dotsTitle)_speed_mode")
            Store.shared.remove("\(dotsTitle)_speed_iconColor")
            Store.shared.remove("\(dotsTitle)_speed_displayValue")
        }
        Store.shared.set(key: "\(dotsTitle)_speed_value", value: false)
        Store.shared.set(key: "\(dotsTitle)_speed_icon", value: "dots")
        Store.shared.set(key: "\(dotsTitle)_speed_mode", value: "twoRows")
        Store.shared.set(key: "\(dotsTitle)_speed_iconColor", value: "default")
        Store.shared.set(key: "\(dotsTitle)_speed_displayValue", value: "oi")
        
        let dotsWidget = SpeedWidget(title: dotsTitle, config: nil, preview: false)
        // Top (output) idle -> hollow ring; bottom (input) active -> filled circle
        dotsWidget.setValue(input: 4096, output: 0)
        _ = dotsWidget.dataWithPDF(inside: dotsWidget.bounds)
        XCTAssertEqual(dotsWidget.shadowSize.width, 8)
        
        let dotsRep = try XCTUnwrap(dotsWidget.bitmapImageRepForCachingDisplay(in: dotsWidget.bounds))
        dotsWidget.cacheDisplay(in: dotsWidget.bounds, to: dotsRep)
        let dotScale = CGFloat(dotsRep.pixelsHigh) / dotsWidget.bounds.height
        let centerX = Int(4 * dotScale)
        // In NSBitmapImageRep (y=0 at top): top dot center is at 4pt from top; top edge at 0.5pt; bottom dot center at 14pt from top
        let topCenterAlpha = dotsRep.colorAt(x: centerX, y: Int(4 * dotScale))?.alphaComponent ?? 1
        let topRingEdgeAlpha = dotsRep.colorAt(x: centerX, y: Int(0.5 * dotScale))?.alphaComponent ?? 0
        let midGapAlpha = dotsRep.colorAt(x: centerX, y: Int(9 * dotScale))?.alphaComponent ?? 1
        let bottomCenterAlpha = dotsRep.colorAt(x: centerX, y: Int(14 * dotScale))?.alphaComponent ?? 0
        XCTAssertEqual(topCenterAlpha, 0, accuracy: 0.05)
        XCTAssertGreaterThan(topRingEdgeAlpha, 0.2)
        XCTAssertEqual(midGapAlpha, 0, accuracy: 0.05)
        XCTAssertGreaterThan(bottomCenterAlpha, 0.8)
        
        let arrowsTitle = "UnitTestSpeedArrows"
        defer {
            Store.shared.remove("\(arrowsTitle)_speed_value")
            Store.shared.remove("\(arrowsTitle)_speed_icon")
            Store.shared.remove("\(arrowsTitle)_speed_mode")
        }
        Store.shared.set(key: "\(arrowsTitle)_speed_value", value: false)
        Store.shared.set(key: "\(arrowsTitle)_speed_icon", value: "arrows")
        Store.shared.set(key: "\(arrowsTitle)_speed_mode", value: "twoRows")
        
        let arrowsWidget = SpeedWidget(title: arrowsTitle, config: ["Symbols": ["Input": "D", "Output": "U"]], preview: false)
        arrowsWidget.setValue(input: 4096, output: 4096)
        let arrowsRep = try XCTUnwrap(arrowsWidget.bitmapImageRepForCachingDisplay(in: arrowsWidget.bounds))
        arrowsWidget.cacheDisplay(in: arrowsWidget.bounds, to: arrowsRep)
        let arrowScale = CGFloat(arrowsRep.pixelsHigh) / arrowsWidget.bounds.height
        // Middle 4pt zone [7pt..11pt] should be completely clear between top and bottom arrows
        for ptY in stride(from: 7.5, through: 10.5, by: 0.5) {
            let py = Int(ptY * arrowScale)
            var rowAlpha: CGFloat = 0
            for px in 0..<arrowsRep.pixelsWide {
                rowAlpha = max(rowAlpha, arrowsRep.colorAt(x: px, y: py)?.alphaComponent ?? 0)
            }
            XCTAssertEqual(rowAlpha, 0, accuracy: 0.05)
        }
    }
    
    private func makeSingleBarWidget(
        title: String,
        values: [[ColorValue]] = [[ColorValue(0.6)]],
        box: Bool = false,
        frame: Bool = true,
        label: Bool = false
    ) -> (SWidget, BarChart) {
        Store.shared.set(key: "\(title)_bar_chart_box", value: box)
        Store.shared.set(key: "\(title)_bar_chart_frame", value: frame)
        Store.shared.set(key: "\(title)_bar_chart_label", value: label)
        let bar = BarChart(title: title, config: nil, preview: false)
        bar.setValue(values)
        _ = bar.dataWithPDF(inside: bar.bounds)
        let sw = SWidget(.barChart, defaultWidget: .barChart, module: title, item: bar, image: NSImage())
        return (sw, bar)
    }
    
    private func cleanupBarChartStore(_ titles: [String]) {
        for t in titles {
            Store.shared.remove("\(t)_bar_chart_box")
            Store.shared.remove("\(t)_bar_chart_frame")
            Store.shared.remove("\(t)_bar_chart_label")
        }
    }
    
    func testCombinedBarChartGroupingRulesAndNonContiguousSplit() throws {
        let titles = ["UTMergeCPU", "UTMergeGPU", "UTMergeRAM", "UTMergeBat", "UTMergeLbl", "UTMergeNoFrame"]
        defer { self.cleanupBarChartStore(titles) }
        
        let (cpuW, cpuBar) = self.makeSingleBarWidget(title: "UTMergeCPU")
        let (gpuW, gpuBar) = self.makeSingleBarWidget(title: "UTMergeGPU")
        let (ramW, ramBar) = self.makeSingleBarWidget(title: "UTMergeRAM")
        let speedItem = SpeedWidget(title: "UTMergeDisk", config: nil, preview: true)
        let diskW = SWidget(.speed, defaultWidget: .speed, module: "UTMergeDisk", item: speedItem, image: NSImage())
        
        // 1. Three contiguous single-bar modules -> 1 shared group (6 + 5 + 7 = 18pt)
        let triple = BarChart.resolveCombinedGroups(activeWidgetsPerModule: [[cpuW], [gpuW], [ramW]], enabled: true)
        XCTAssertEqual(triple.positions, [.leading, .middle, .trailing])
        XCTAssertEqual(triple.spans, [CombinedBarGroupSpan(range: 0..<3, style: .frame)])
        cpuBar.setGroupPosition(triple.positions[0])
        gpuBar.setGroupPosition(triple.positions[1])
        ramBar.setGroupPosition(triple.positions[2])
        XCTAssertEqual(cpuBar.frame.width, 6)
        XCTAssertEqual(gpuBar.frame.width, 5)
        XCTAssertEqual(ramBar.frame.width, 7)
        XCTAssertEqual(cpuBar.frame.width + gpuBar.frame.width + ramBar.frame.width, 18)
        
        // 2. Reordered to [CPU, GPU, Disk, RAM] -> [CPU|GPU] (6 + 7 = 13pt) + Disk + standalone [RAM] (9pt)
        let split = BarChart.resolveCombinedGroups(activeWidgetsPerModule: [[cpuW], [gpuW], [diskW], [ramW]], enabled: true)
        XCTAssertEqual(split.positions, [.leading, .trailing, .alone, .alone])
        XCTAssertEqual(split.spans, [CombinedBarGroupSpan(range: 0..<2, style: .frame)])
        cpuBar.setGroupPosition(split.positions[0])
        gpuBar.setGroupPosition(split.positions[1])
        ramBar.setGroupPosition(split.positions[3])
        XCTAssertEqual(cpuBar.frame.width + gpuBar.frame.width, 13)
        XCTAssertEqual(ramBar.frame.width, 9)
        
        // 3. Toggle disabled -> all revert to standalone 9pt
        let disabled = BarChart.resolveCombinedGroups(activeWidgetsPerModule: [[cpuW], [gpuW], [ramW]], enabled: false)
        XCTAssertEqual(disabled.positions, [.alone, .alone, .alone])
        XCTAssertTrue(disabled.spans.isEmpty)
        cpuBar.setGroupPosition(.alone)
        gpuBar.setGroupPosition(.alone)
        ramBar.setGroupPosition(.alone)
        XCTAssertEqual(cpuBar.frame.width, 9)
        XCTAssertEqual(gpuBar.frame.width, 9)
        XCTAssertEqual(ramBar.frame.width, 9)
        
        // 4. Multi-widget module, multi-column bar, label=true, frameless, or Frame-vs-Box mismatch do not cross-merge
        let miniW = SWidget(.mini, defaultWidget: .mini, module: "UTMergeCPU", item: Mini(title: "UTMergeCPU", config: nil, preview: true), image: NSImage())
        let multiWidget = BarChart.resolveCombinedGroups(activeWidgetsPerModule: [[miniW, cpuW], [gpuW], [ramW]], enabled: true)
        XCTAssertEqual(multiWidget.positions, [.alone, .leading, .trailing])
        XCTAssertEqual(multiWidget.spans, [CombinedBarGroupSpan(range: 1..<3, style: .frame)])
        
        cpuBar.setValue([[ColorValue(0.3)], [ColorValue(0.7)]])
        let multiCol = BarChart.resolveCombinedGroups(activeWidgetsPerModule: [[cpuW], [gpuW], [ramW]], enabled: true)
        XCTAssertEqual(multiCol.positions, [.alone, .leading, .trailing])
        cpuBar.setValue([[ColorValue(0.6)]])
        
        let (lblW, _) = self.makeSingleBarWidget(title: "UTMergeLbl", label: true)
        let (noFrameW, _) = self.makeSingleBarWidget(title: "UTMergeNoFrame", box: false, frame: false)
        let (boxW1, _) = self.makeSingleBarWidget(title: "UTMergeBat", box: true, frame: false)
        let mixed = BarChart.resolveCombinedGroups(
            activeWidgetsPerModule: [[lblW], [cpuW], [gpuW], [boxW1], [noFrameW]],
            enabled: true
        )
        XCTAssertEqual(mixed.positions, [.alone, .leading, .trailing, .alone, .alone])
        XCTAssertEqual(mixed.spans, [CombinedBarGroupSpan(range: 1..<3, style: .frame)])
    }
    
    func testCombinedBarChartSharedFramePixelGeometry() throws {
        let titles = ["UTPxCPU", "UTPxGPU", "UTPxRAM"]
        defer { self.cleanupBarChartStore(titles) }
        
        let (_, cpuBar) = self.makeSingleBarWidget(title: "UTPxCPU", values: [[ColorValue(1.0, color: .systemPink)]])
        let (_, gpuBar) = self.makeSingleBarWidget(title: "UTPxGPU", values: [[ColorValue(1.0, color: .systemGreen)]])
        let (_, ramBar) = self.makeSingleBarWidget(title: "UTPxRAM", values: [[
            ColorValue(0.5, color: .systemBlue),
            ColorValue(0.5, color: .systemRed)
        ]])
        
        cpuBar.setGroupPosition(.leading)
        gpuBar.setGroupPosition(.middle)
        ramBar.setGroupPosition(.trailing)
        
        let container = NSView(frame: NSRect(x: 0, y: 0, width: 18, height: 22))
        let sharedFrame = CombinedBarGroupFrameView(frame: NSRect(x: 0, y: 2, width: 18, height: 18), style: .frame)
        container.addSubview(sharedFrame)
        
        cpuBar.setFrameOrigin(NSPoint(x: 0, y: 2))
        gpuBar.setFrameOrigin(NSPoint(x: 6, y: 2))
        ramBar.setFrameOrigin(NSPoint(x: 11, y: 2))
        container.addSubview(cpuBar)
        container.addSubview(gpuBar)
        container.addSubview(ramBar)
        
        let rep = try XCTUnwrap(container.bitmapImageRepForCachingDisplay(in: container.bounds))
        container.cacheDisplay(in: container.bounds, to: rep)
        let scale = CGFloat(rep.pixelsWide) / container.bounds.width
        let midY = Int(11.0 * scale)
        
        func alpha(atPtX ptX: CGFloat) -> CGFloat {
            rep.colorAt(x: Int(ptX * scale), y: midY)?.alphaComponent ?? 0
        }
        
        // 1pt border [0..1], 1pt padding [1..2], 4pt bars [2..6], [7..11], [12..16] separated by 1pt gaps [6..7], [11..12], 1pt padding [16..17], 1pt border [17..18]
        XCTAssertGreaterThan(alpha(atPtX: 0.5), 0.2)
        XCTAssertEqual(alpha(atPtX: 1.5), 0, accuracy: 0.05)
        for barX in [2.5, 5.5, 7.5, 10.5, 12.5, 15.5] {
            XCTAssertGreaterThan(alpha(atPtX: barX), 0.85)
        }
        XCTAssertEqual(alpha(atPtX: 6.5), 0, accuracy: 0.05)
        XCTAssertEqual(alpha(atPtX: 11.5), 0, accuracy: 0.05)
        XCTAssertEqual(alpha(atPtX: 16.5), 0, accuracy: 0.05)
        XCTAssertGreaterThan(alpha(atPtX: 17.5), 0.2)
    }
}
