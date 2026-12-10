import AppKit
import SwiftUI

struct LogView: View {
    @ObservedObject var log: CopyLog
    @State private var query = ""
    @State private var range: DateRange = .all
    @State private var copiedID: UUID?

    enum DateRange: String, CaseIterable, Identifiable {
        case all = "Tüm tarihler", today = "Bugün", yesterday = "Dün", week = "Son 7 gün", month = "Son 30 gün"
        var id: Self { self }

        func contains(_ date: Date) -> Bool {
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: Date())
            switch self {
            case .all: return true
            case .today: return date >= today
            case .yesterday: return calendar.isDateInYesterday(date)
            case .week: return date >= calendar.date(byAdding: .day, value: -6, to: today)!
            case .month: return date >= calendar.date(byAdding: .day, value: -29, to: today)!
            }
        }
    }

    private var filtered: [LogEntry] {
        let needle = query.trimmingCharacters(in: .whitespaces)
        return log.entries.filter { entry in
            guard range.contains(entry.date) else { return false }
            guard !needle.isEmpty else { return true }
            return entry.text?.localizedCaseInsensitiveContains(needle) ?? false
        }
    }

    private var days: [(day: Date, entries: [LogEntry])] {
        var result: [(day: Date, entries: [LogEntry])] = []
        for entry in filtered {
            let day = Calendar.current.startOfDay(for: entry.date)
            if result.last?.day == day {
                result[result.count - 1].entries.append(entry)
            } else {
                result.append((day, [entry]))
            }
        }
        return result
    }

    var body: some View {
        let days = days
        VStack(spacing: 0) {
            HStack {
                TextField("Ara", text: $query)
                    .textFieldStyle(.roundedBorder)
                Picker("", selection: $range) {
                    ForEach(DateRange.allCases) { Text($0.rawValue).tag($0) }
                }
                .labelsHidden()
                .frame(width: 140)
            }
            .padding(10)
            Divider()
            if days.isEmpty {
                Text(log.entries.isEmpty ? "Günlük boş" : "Sonuç yok")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(days, id: \.day) { group in
                        Section(group.day.formatted(date: .complete, time: .omitted)) {
                            ForEach(group.entries) { row($0) }
                        }
                    }
                }
            }
            Divider()
            Text("\(filtered.count) kayıt")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(6)
        }
        .frame(minWidth: 420, minHeight: 360)
    }

    private func row(_ entry: LogEntry) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(entry.date.formatted(date: .omitted, time: .standard))
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(.secondary)
            if let text = entry.text {
                Text(text)
                    .font(.system(size: 12))
                    .lineLimit(4)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Group {
                    if let image = log.image(for: entry) {
                        Image(nsImage: image).resizable().scaledToFit()
                    } else {
                        Text("Görsel").foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: 80, alignment: .leading)
            }
            Button(copiedID == entry.id ? "Kopyalandı" : "Kopyala") {
                log.copyToPasteboard(entry)
                copiedID = entry.id
            }
            .controlSize(.small)
        }
        .padding(.vertical, 2)
    }
}
