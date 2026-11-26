//
//  PopMenuTests.swift
//  PopMenuTests
//
//  Created by Cali Castle on 4/12/18.
//  Copyright © 2018 Cali Castle. All rights reserved.
//

import XCTest
@testable import PopMenu

class PopMenuTests: XCTestCase {
    
    override func setUp() {
        super.setUp()
        // Put setup code here. This method is called before the invocation of each test method in the class.
    }
    
    override func tearDown() {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
        super.tearDown()
    }
    
    func testBackgroundFillsResizedBoundsAndContentAdapts() {
        let appearance = PopMenuAppearance()
        appearance.popMenuBackgroundStyle = .blurred(.dark)
        let actions = [
            PopMenuDefaultAction(title: "First Action"),
            PopMenuDefaultAction(title: "Second Action")
        ]
        let menu = PopMenuViewController(actions: actions, appearance: appearance)
        menu.loadViewIfNeeded()
        
        // Simulate presenting / unfolding into a larger screen (e.g. iPhone Duo / iPad)
        let unfoldedSize = CGSize(width: 820, height: 1180)
        menu.view.frame = CGRect(origin: .zero, size: unfoldedSize)
        menu.refreshLayout(for: unfoldedSize)
        menu.view.layoutIfNeeded()
        
        XCTAssertEqual(menu.backgroundView.frame, CGRect(origin: .zero, size: unfoldedSize))
        XCTAssertEqual(menu.backgroundView.subviews.first?.frame, CGRect(origin: .zero, size: unfoldedSize))
        XCTAssertEqual(menu.contentFrame.midX, unfoldedSize.width / 2, accuracy: 0.5)
        XCTAssertEqual(menu.contentFrame.midY, unfoldedSize.height / 2, accuracy: 0.5)
        XCTAssertEqual(menu.contentLeftConstraint.constant, menu.contentFrame.origin.x, accuracy: 0.5)
        XCTAssertEqual(menu.contentTopConstraint.constant, menu.contentFrame.origin.y, accuracy: 0.5)
    }
    
    func testPerformanceExample() {
        // This is an example of a performance test case.
        self.measure {
            // Put the code you want to measure the time of here.
        }
    }
    
}
