//
//  Item.swift
//  Cassetta
//
//  Created by oleg fresi on 11/12/2026.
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
