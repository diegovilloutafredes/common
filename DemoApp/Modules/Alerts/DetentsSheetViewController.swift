//
//  DetentsSheetViewController.swift
//  DemoApp
//

import Common
import UIKit

// MARK: - DetentsSheetViewController
/// The detents demo's content. A static screen, so a `BaseViewController` with no view model; the presenting
/// controller sets the detents.
final class DetentsSheetViewController: BaseViewController {
    @UIViewBuilder override var mainView: UIView {
        VStack(alignment: .center, margins: .init(all: 24), spacing: 12) {
            UILabel("Detents sheet")
                .font(.boldSystemFont(ofSize: 20))
                .textColor(.label)
            UILabel("Opens at .medium; drag it up for .large. The detents come from the sheetPresentationController chainable. A save that fails while this sheet is up shows its alert once you swipe the sheet down.")
                .font(.systemFont(ofSize: 14))
                .textColor(.secondaryLabel)
                .numberOfLines(0)
                .textAlignment(.center)
        }.setConstraints { $0.snapLeadTopTrail(to: $1.safeAreaLayoutGuide) }
    }

    override func setupView() {
        super.setupView()
        view.backgroundColor(.systemBackground)
    }
}
