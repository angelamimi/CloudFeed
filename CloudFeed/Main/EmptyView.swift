//
//  EmptyView.swift
//  CloudFeed
//
//  Created by Angela Jarosz on 4/6/23.
//  Copyright © 2023 Angela Jarosz. All rights reserved.
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//
//  This program is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of
//  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//  GNU General Public License for more details.
//
//  You should have received a copy of the GNU General Public License
//  along with this program.  If not, see <http://www.gnu.org/licenses/>.
//

import os.log
import UIKit

class EmptyView: UIView {

    internal var view: UIView!

    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var descriptionLabel: UILabel!
    @IBOutlet weak var emptyImage: UIImageView!
    @IBOutlet weak var ellipsisImage: UIImageView!

    private var animator: UIViewPropertyAnimator?
    private var displayAnimator: UIViewPropertyAnimator?
    private var setupAnimator: UIViewPropertyAnimator?

    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier!,
        category: String(describing: EmptyView.self)
    )

    override init(frame: CGRect) {
        super.init(frame: frame)
        initView()
        initElements()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        initView()
        initElements()
    }

    func hide(animate: Bool = true) {
        setVisibility(isHidden: true, animate: animate)
    }

    func setup(imageSystemName: String, title: String, description: String, ellipsis: Bool) {

        let configuration = UIImage.SymbolConfiguration(pointSize: 48)
        let image = UIImage(systemName: imageSystemName, withConfiguration: configuration)

        if setupAnimator?.isRunning == true {
            setupAnimator?.stopAnimation(true)
            setupAnimator?.finishAnimation(at: .current)
        }

        setupAnimator?.addAnimations({ [weak self] in
            self?.alpha = 0
        })

        setupAnimator?.addCompletion({ [weak self] _ in
            self?.update(image: image, title: title, description: description, ellipsis: ellipsis)
            self?.display()
        })

        setupAnimator?.startAnimation()
    }

    private func update(image: UIImage?, title: String, description: String, ellipsis: Bool) {
        emptyImage.image = image
        titleLabel.text = title
        descriptionLabel.text = description
        descriptionLabel.isHidden = description.isEmpty
        ellipsisImage.isHidden = !ellipsis
    }

    private func display() {

        guard alpha == 0 else { return }

        isHidden = false

        if animator?.isRunning == true {
            animator?.stopAnimation(true)
            animator?.finishAnimation(at: .current)
        }

        if displayAnimator?.isRunning == true {
            displayAnimator?.stopAnimation(true)
            displayAnimator?.finishAnimation(at: .current)
        }

        displayAnimator?.addAnimations({ [weak self] in
            self?.alpha = 1
        })

        displayAnimator?.startAnimation()
    }

    private func setVisibility(isHidden: Bool, animate: Bool) {

        if displayAnimator?.isRunning == true {
            displayAnimator?.stopAnimation(true)
            displayAnimator?.finishAnimation(at: .current)
        }

        if animate {
            self.isHidden = isHidden

            if animator?.isRunning == true {
                animator?.stopAnimation(true)
                animator?.finishAnimation(at: .current)
            }

            animator?.addAnimations({ [weak self] in
                self?.alpha = isHidden ? 0 : 1
            })

            animator?.addCompletion({ [weak self] _ in
                self?.isHidden = isHidden
            })

            animator?.startAnimation()
        } else {
            self.isHidden = isHidden
            alpha = isHidden ? 0 : 1
        }
    }

    private func initView() {

        view = loadViewFromNib()

        view.frame = bounds
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        alpha = 0

        addSubview(view)
    }

    private func initElements() {

        animator = UIViewPropertyAnimator(duration: 0.4, curve: .linear)
        animator?.isInterruptible = true

        displayAnimator = UIViewPropertyAnimator(duration: 0.4, curve: .linear)
        displayAnimator?.isInterruptible = true

        setupAnimator = UIViewPropertyAnimator(duration: 0.4, curve: .linear)
        setupAnimator?.isInterruptible = true

        let configuration = UIImage.SymbolConfiguration(pointSize: 50)
        let image = UIImage(systemName: "ellipsis", withConfiguration: configuration)
        ellipsisImage.image = image
        ellipsisImage.addSymbolEffect(.variableColor.cumulative.dimInactiveLayers)
    }

    private func loadViewFromNib() -> UIView {
        let bundle = Bundle(for: type(of: self))
        let nib = UINib(nibName: "EmptyView", bundle: bundle)
        let view = nib.instantiate(withOwner: self, options: nil).first as? UIView

        return view ?? UIView()
    }
}
