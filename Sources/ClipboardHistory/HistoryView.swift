import AppKit
import SwiftUI

struct HistoryView: View {
    @ObservedObject var store: ClipboardStore
    @ObservedObject var selection: HistorySelection
    var onSelect: (ClipboardItem) -> Void

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            if store.items.isEmpty {
                emptyState
            } else {
                list
            }
        }
        .frame(width: 360, height: 440)
        .background(.regularMaterial)
    }

    private var header: some View {
        HStack {
            Text("Clipboard Geçmişi")
                .font(.headline)
            Spacer()
            Text("⇧⌘V  ·  Esc")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var emptyState: some View {
        Text("Henüz kayıt yok")
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var list: some View {
        List(store.items, selection: $selection.selectedID) { item in
            HistoryRow(item: item, thumbnail: store.thumbnail(for: item))
                .tag(item.id)
                .contentShape(Rectangle())
                .onTapGesture { onSelect(item) }
                .contextMenu {
                    Button(item.isPinned ? "Sabiti kaldır" : "Sabitle") {
                        store.togglePin(item)
                    }
                }
        }
        .listStyle(.sidebar)
        .listRowBackground(Color.clear)
    }
}

private struct HistoryRow: View {
    let item: ClipboardItem
    let thumbnail: NSImage?

    var body: some View {
        HStack(spacing: 10) {
            icon
            Text(item.preview)
                .font(.system(size: 13))
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            if item.isPinned {
                Image(systemName: "pin.fill")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private var icon: some View {
        if item.kind == .image, let thumbnail {
            Image(nsImage: thumbnail)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 36, height: 36)
                .clipShape(RoundedRectangle(cornerRadius: 4))
        } else {
            Image(systemName: "doc.on.clipboard")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .frame(width: 36, height: 36)
        }
    }
}
