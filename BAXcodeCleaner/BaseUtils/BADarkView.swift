//
//  BADarkView.swift
//  BAXcodeCleaner
//
//  Created by arvinnie on 2021/2/2.
//  Copyright © 2021 BenArvin. All rights reserved.
//

import Cocoa

public class BADarkView: NSView {
    /// 外观变化时回调，用于让宿主刷新 layer 颜色
    public var onAppearanceChanged: (() -> Void)?
    
    public override func layout() {
        super.layout()
    }
    
    public override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        self.onAppearanceChanged?()
    }
}
