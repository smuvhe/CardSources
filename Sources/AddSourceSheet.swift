import SwiftUI

struct AddSourceSheet: View {
    @ObservedObject var store: SourceStore
    @Environment(\.dismiss) private var dismiss

    @State private var urlText = ""
    @State private var isAdding = false
    @State private var errorMessage: String?
    @State private var pendingRemoval: SourceStore.SourceItem?
    @FocusState private var fieldFocused: Bool

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        TextField("https://example.com/apps.json", text: $urlText)
                            .textContentType(.URL)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .focused($fieldFocused)
                            .disabled(isAdding)
                            .onSubmit { addSource() }

                        if let errorMessage {
                            Label(errorMessage, systemImage: "exclamationmark.circle.fill")
                                .font(.footnote)
                                .foregroundStyle(.red)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Button(action: addSource) {
                            HStack {
                                Spacer()
                                if isAdding {
                                    ProgressView().tint(.white)
                                } else {
                                    Text(L10n.t("添加源", "Add Source")).fontWeight(.semibold)
                                }
                                Spacer()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(urlText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isAdding)
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text(L10n.t("添加源", "Add a Source"))
                } footer: {
                    Text(L10n.t(
                        "支持 AltStore / SideStore 源 JSON 地址；不带 https:// 时会自动补全。",
                        "Paste an AltStore / SideStore source JSON URL. https:// is added automatically when missing."
                    ))
                }

                Section {
                    if store.sources.isEmpty {
                        Text(L10n.t("还没有添加任何源。", "No sources added yet."))
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(store.sources) { item in
                            HStack(spacing: 12) {
                                IconView(url: item.primaryIconURL, size: 36, cornerRadius: 9)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.displayName)
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(1)
                                    Text(item.url.absoluteString)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                    if let error = item.error {
                                        Text(error)
                                            .font(.caption2)
                                            .foregroundStyle(.orange)
                                            .lineLimit(1)
                                    }
                                }
                                Spacer(minLength: 0)
                                if item.isLoading {
                                    ProgressView()
                                } else {
                                    Button(role: .destructive) {
                                        pendingRemoval = item
                                    } label: {
                                        Image(systemName: "trash")
                                    }
                                    .buttonStyle(.borderless)
                                    .accessibilityLabel(L10n.t("移除源", "Remove Source"))
                                }
                            }
                        }
                        .onDelete { offsets in
                            if let index = offsets.first, store.sources.indices.contains(index) {
                                pendingRemoval = store.sources[index]
                            }
                        }
                    }
                } header: {
                    Text(L10n.t("已添加的源", "Added Sources"))
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(L10n.t("添加源", "Add Source"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("完成", "Done")) {
                        dismiss()
                    }
                }
            }
            .confirmationDialog(
                L10n.t("移除源？", "Remove Source?"),
                isPresented: Binding(
                    get: { pendingRemoval != nil },
                    set: { if !$0 { pendingRemoval = nil } }
                ),
                titleVisibility: .visible,
                presenting: pendingRemoval
            ) { item in
                Button(L10n.t("移除", "Remove"), role: .destructive) {
                    store.removeSource(item)
                    pendingRemoval = nil
                }
                Button(L10n.t("取消", "Cancel"), role: .cancel) {
                    pendingRemoval = nil
                }
            } message: { item in
                Text(L10n.t(
                    "将移除“\(item.displayName)”及其缓存。",
                    "This removes “\(item.displayName)” and its cache."
                ))
            }
        }
    }

    private func addSource() {
        let value = urlText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, !isAdding else { return }
        isAdding = true
        errorMessage = nil
        Task { @MainActor in
            let error = await store.addSource(from: value)
            isAdding = false
            if let error {
                errorMessage = error
            } else {
                urlText = ""
                fieldFocused = false
            }
        }
    }
}
