//
//  Item.swift
//  Heard
//
//  Created by 周陆延 on 2026/5/8.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
