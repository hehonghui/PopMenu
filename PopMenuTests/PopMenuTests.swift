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

    /// Verifies that Blurred Style PopMenu covers the entire window (never stuck in the top-left corner)
    /// across iOS 15–27 on iPhone, iPad, and iPhone Duo, including dynamic container resizing.
    func testBlurredStylePopMenuFillsFullWindowAcrossDevices() {
        let styles: [(name: String, style: UIBlurEffect.Style)] = [
            ("blurred_dark", .dark),
            ("blurred_light", .light)
        ]

        let hasActiveScene = activeWindowScene() != nil

        for (styleName, blurStyle) in styles {
            let window = makeTestWindow()
            let hostVC = makePatternedHostViewController(title: "\(deviceLabel()) • \(styleName)")
            window.rootViewController = hostVC
            window.makeKeyAndVisible()
            window.layoutIfNeeded()

            let appearance = PopMenuAppearance()
            appearance.popMenuBackgroundStyle = .blurred(blurStyle)
            let actions = [
                PopMenuDefaultAction(title: "Save to List"),
                PopMenuDefaultAction(title: "Favorite"),
                PopMenuDefaultAction(title: "Add to Cart"),
                PopMenuDefaultAction(title: "Download")
            ]
            let menu = PopMenuViewController(actions: actions, appearance: appearance)

            if hasActiveScene {
                // Hosted in a real UIApplication/UIWindowScene: exercise full PopMenuPresentAnimationController transition.
                let presentedExpectation = expectation(description: "Present \(styleName) PopMenu")
                hostVC.present(menu, animated: true) {
                    presentedExpectation.fulfill()
                }
                wait(for: [presentedExpectation], timeout: 5.0)
            } else {
                // Hostless xctest fallback: UIViewController.present completion does not run without a UIApplication scene.
                hostVC.addChildViewController(menu)
                menu.view.frame = hostVC.view.bounds
                menu.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                hostVC.view.addSubview(menu.view)
                menu.didMove(toParentViewController: hostVC)
                menu.refreshLayout(for: window.bounds.size)
            }

            window.layoutIfNeeded()
            menu.view.layoutIfNeeded()

            assertBlurredPopMenuFillsWindow(menu, in: window, context: styleName)
            captureScreenshot(of: window, useDrawHierarchy: hasActiveScene, named: "\(sanitizedDeviceLabel())_\(styleName)")

            // Simulate window/container resize (e.g. unfolding iPhone Duo or iPad multitasking)
            // and verify the blurred background never remains stuck in the top-left partial region.
            let resizedSize = CGSize(width: window.bounds.width + 240, height: window.bounds.height + 160)
            window.frame = CGRect(origin: .zero, size: resizedSize)
            if hasActiveScene {
                if menu.view.superview === window {
                    menu.view.frame = window.bounds
                } else if let transitionContainer = menu.view.superview {
                    transitionContainer.frame = window.bounds
                    menu.view.frame = transitionContainer.bounds
                }
            } else {
                hostVC.view.frame = window.bounds
                menu.view.frame = hostVC.view.bounds
            }
            window.layoutIfNeeded()
            menu.view.layoutIfNeeded()

            assertBlurredPopMenuFillsWindow(menu, in: window, context: "\(styleName)_resized")

            if hasActiveScene {
                let dismissedExpectation = expectation(description: "Dismiss \(styleName) PopMenu")
                menu.dismiss(animated: false) {
                    dismissedExpectation.fulfill()
                }
                wait(for: [dismissedExpectation], timeout: 5.0)
            } else {
                menu.willMove(toParentViewController: nil)
                menu.view.removeFromSuperview()
                menu.removeFromParentViewController()
            }
            window.isHidden = true
        }
    }

    // MARK: - Helpers

    private func activeWindowScene() -> UIWindowScene? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
    }

    private func makeTestWindow() -> UIWindow {
        if let windowScene = activeWindowScene() {
            let window = UIWindow(windowScene: windowScene)
            if window.bounds.size == .zero {
                window.frame = windowScene.coordinateSpace.bounds
            }
            return window
        }
        return UIWindow(frame: UIScreen.main.bounds)
    }

    private func makePatternedHostViewController(title: String) -> UIViewController {
        let vc = UIViewController()
        vc.view.backgroundColor = .systemBackground

        // Four colored quadrants make any partial top-left blur bug immediately visible in screenshots.
        let colors: [UIColor] = [.systemBlue, .systemOrange, .systemGreen, .systemPurple]
        let topStack = UIStackView()
        topStack.axis = .horizontal
        topStack.distribution = .fillEqually
        let bottomStack = UIStackView()
        bottomStack.axis = .horizontal
        bottomStack.distribution = .fillEqually

        for (index, color) in colors.enumerated() {
            let tile = UIView()
            tile.backgroundColor = color
            let label = UILabel()
            label.translatesAutoresizingMaskIntoConstraints = false
            label.text = ["TOP-LEFT", "TOP-RIGHT", "BOTTOM-LEFT", "BOTTOM-RIGHT"][index]
            label.font = .boldSystemFont(ofSize: 22)
            label.textColor = .white
            tile.addSubview(label)
            NSLayoutConstraint.activate([
                label.centerXAnchor.constraint(equalTo: tile.centerXAnchor),
                label.centerYAnchor.constraint(equalTo: tile.centerYAnchor)
            ])
            (index < 2 ? topStack : bottomStack).addArrangedSubview(tile)
        }

        let rootStack = UIStackView(arrangedSubviews: [topStack, bottomStack])
        rootStack.translatesAutoresizingMaskIntoConstraints = false
        rootStack.axis = .vertical
        rootStack.distribution = .fillEqually
        vc.view.addSubview(rootStack)

        let banner = UILabel()
        banner.translatesAutoresizingMaskIntoConstraints = false
        banner.text = title
        banner.font = .boldSystemFont(ofSize: 18)
        banner.textColor = .white
        banner.backgroundColor = UIColor.black.withAlphaComponent(0.6)
        banner.textAlignment = .center
        vc.view.addSubview(banner)

        NSLayoutConstraint.activate([
            rootStack.topAnchor.constraint(equalTo: vc.view.topAnchor),
            rootStack.bottomAnchor.constraint(equalTo: vc.view.bottomAnchor),
            rootStack.leadingAnchor.constraint(equalTo: vc.view.leadingAnchor),
            rootStack.trailingAnchor.constraint(equalTo: vc.view.trailingAnchor),
            banner.topAnchor.constraint(equalTo: vc.view.safeAreaLayoutGuide.topAnchor, constant: 12),
            banner.centerXAnchor.constraint(equalTo: vc.view.centerXAnchor),
            banner.heightAnchor.constraint(equalToConstant: 36),
            banner.widthAnchor.constraint(greaterThanOrEqualToConstant: 240)
        ])

        return vc
    }

    private func assertBlurredPopMenuFillsWindow(
        _ menu: PopMenuViewController,
        in window: UIWindow,
        context: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let expectedBounds = window.bounds
        XCTAssertGreaterThan(expectedBounds.width, 0, "Window width must be > 0 (\(context))", file: file, line: line)
        XCTAssertGreaterThan(expectedBounds.height, 0, "Window height must be > 0 (\(context))", file: file, line: line)

        // 1. PopMenu root view must fill the entire window.
        let menuFrameInWindow = menu.view.convert(menu.view.bounds, to: window)
        XCTAssertEqual(menuFrameInWindow.origin.x, 0, accuracy: 1.0, "Menu view origin.x (\(context))", file: file, line: line)
        XCTAssertEqual(menuFrameInWindow.origin.y, 0, accuracy: 1.0, "Menu view origin.y (\(context))", file: file, line: line)
        XCTAssertEqual(menuFrameInWindow.width, expectedBounds.width, accuracy: 1.0, "Menu view width must match window (\(context))", file: file, line: line)
        XCTAssertEqual(menuFrameInWindow.height, expectedBounds.height, accuracy: 1.0, "Menu view height must match window (\(context))", file: file, line: line)

        // 2. Background view and its UIVisualEffectView must fill the entire window (not top-left only).
        let bgFrameInWindow = menu.backgroundView.convert(menu.backgroundView.bounds, to: window)
        XCTAssertEqual(bgFrameInWindow.origin.x, 0, accuracy: 1.0, "Background origin.x (\(context))", file: file, line: line)
        XCTAssertEqual(bgFrameInWindow.origin.y, 0, accuracy: 1.0, "Background origin.y (\(context))", file: file, line: line)
        XCTAssertEqual(bgFrameInWindow.width, expectedBounds.width, accuracy: 1.0, "Background width must match window (\(context))", file: file, line: line)
        XCTAssertEqual(bgFrameInWindow.height, expectedBounds.height, accuracy: 1.0, "Background height must match window (\(context))", file: file, line: line)

        let blurView = menu.backgroundView.subviews.first { $0 is UIVisualEffectView }
        XCTAssertNotNil(blurView, "Blurred style must add a UIVisualEffectView (\(context))", file: file, line: line)
        if let blurView = blurView {
            let blurFrameInWindow = blurView.convert(blurView.bounds, to: window)
            XCTAssertEqual(blurFrameInWindow.origin.x, 0, accuracy: 1.0, "Blur origin.x (\(context))", file: file, line: line)
            XCTAssertEqual(blurFrameInWindow.origin.y, 0, accuracy: 1.0, "Blur origin.y (\(context))", file: file, line: line)
            XCTAssertEqual(blurFrameInWindow.width, expectedBounds.width, accuracy: 1.0, "Blur width must fill window (\(context))", file: file, line: line)
            XCTAssertEqual(blurFrameInWindow.height, expectedBounds.height, accuracy: 1.0, "Blur height must fill window (\(context))", file: file, line: line)
        }

        // 3. Menu container must be centered in window (not stuck in top-left corner) and fit inside bounds.
        let containerFrameInWindow = menu.containerView.convert(menu.containerView.bounds, to: window)
        XCTAssertGreaterThan(containerFrameInWindow.width, 0, "Container width > 0 (\(context))", file: file, line: line)
        XCTAssertGreaterThan(containerFrameInWindow.height, 0, "Container height > 0 (\(context))", file: file, line: line)
        XCTAssertTrue(expectedBounds.insetBy(dx: -1, dy: -1).contains(containerFrameInWindow), "Container must lie within window (\(context))", file: file, line: line)
        XCTAssertEqual(containerFrameInWindow.midX, expectedBounds.midX, accuracy: 1.0, "Container must be horizontally centered (\(context))", file: file, line: line)
        XCTAssertEqual(containerFrameInWindow.midY, expectedBounds.midY, accuracy: 1.0, "Container must be vertically centered (\(context))", file: file, line: line)
        XCTAssertEqual(menu.contentView.frame, menu.containerView.bounds, "Content view must fill container (\(context))", file: file, line: line)
    }

    private func captureScreenshot(of window: UIWindow, useDrawHierarchy: Bool, named name: String) {
        let renderer = UIGraphicsImageRenderer(bounds: window.bounds)
        let pngData = renderer.pngData { context in
            if useDrawHierarchy {
                window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
            } else {
                window.layer.render(in: context.cgContext)
            }
        }

        if let image = UIImage(data: pngData) {
            let attachment = XCTAttachment(image: image)
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }

        if let dir = ProcessInfo.processInfo.environment["POPMENU_SCREENSHOT_DIR"], !dir.isEmpty {
            let dirURL = URL(fileURLWithPath: dir, isDirectory: true)
            try? FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)
            let fileURL = dirURL.appendingPathComponent("\(name).png")
            try? pngData.write(to: fileURL)
        }
    }

    private func deviceLabel() -> String {
        if let simName = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"], !simName.isEmpty {
            return "\(simName) (iOS \(UIDevice.current.systemVersion))"
        }
        return "\(UIDevice.current.name) (iOS \(UIDevice.current.systemVersion))"
    }

    private func sanitizedDeviceLabel() -> String {
        let raw = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? UIDevice.current.name
        let version = UIDevice.current.systemVersion.replacingOccurrences(of: ".", with: "_")
        let clean = raw
            .replacingOccurrences(of: " ", with: "_")
            .replacingOccurrences(of: "(", with: "")
            .replacingOccurrences(of: ")", with: "")
        return "\(clean)_iOS\(version)"
    }

}
