//
//  RemoteBadge.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 23/12/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import SwiftUI

struct RemoteBadge: View {
    let status: RemoteStatus

    var body: some View {
        Image(systemName: self.status.imageName)
            .foregroundStyle(.secondary)
            .font(.caption)
            .help(self.tooltip)
            .accessibilityLabel(self.accessibilityLabel)
            .accessibilityIdentifier(self.accessibilityIdentifier)
    }

    // MARK: Private

    private var tooltip: String {
        switch self.status {
        case .remoteOnly:
            String(
                localized: "Only on the git remote",
                comment: "Tooltip for the badge on items that only exist on the git remote"
            )
        case .closedOnRemote:
            String(
                localized: "Closed on the git remote",
                comment: "Tooltip for the mark on open items that were closed on the git remote"
            )
        }
    }

    private var accessibilityLabel: Text {
        switch self.status {
        case .remoteOnly:
            Text(
                "Only on the git remote",
                tableName: "Accessibility",
                bundle: .main,
                comment: "Accessibility label for the badge on items that only exist on the git remote"
            )
        case .closedOnRemote:
            Text(
                "Closed on the git remote",
                tableName: "Accessibility",
                bundle: .main,
                comment: "Accessibility label for the mark on open items that were closed on the git remote"
            )
        }
    }

    private var accessibilityIdentifier: String {
        switch self.status {
        case .remoteOnly:
            "RemoteBadge.cloudImage"
        case .closedOnRemote:
            "ItemRow.closedOnRemoteIndicator"
        }
    }
}

#Preview {
    HStack {
        RemoteBadge(status: .remoteOnly)
        RemoteBadge(status: .closedOnRemote)
    }
    .padding()
}
