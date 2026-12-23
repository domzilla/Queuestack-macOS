//
//  RemoteBadge.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 23/12/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import SwiftUI

struct RemoteBadge: View {
    var body: some View {
        Image(systemName: "cloud")
            .foregroundStyle(.secondary)
            .font(.caption)
            .help(String(
                localized: "Only on the git remote",
                comment: "Tooltip for the badge on items that only exist on the git remote"
            ))
            .accessibilityLabel(Text(
                "Only on the git remote",
                tableName: "Accessibility",
                bundle: .main,
                comment: "Accessibility label for the badge on items that only exist on the git remote"
            ))
            .accessibilityIdentifier("RemoteBadge.cloudImage")
    }
}

#Preview {
    RemoteBadge()
        .padding()
}
