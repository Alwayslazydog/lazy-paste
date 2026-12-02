import Foundation
import Combine
import SwiftUI
import LazyPasteCore

final class HistoryPanelViewModel: ObservableObject {
    @Published var items: [ClipboardItem] = []
    @Published var totalCount: Int = 0
    @Published var searchQuery: String = "" {
        didSet {
            selectedIndex = 0
            reload()
        }
    }
    @Published var selectedFilter: ClipboardFilter = .all {
        didSet {
            selectedIndex = 0
            reload()
        }
    }
    @Published var selectedIndex: Int = 0
    @Published var isPresented: Bool = false
    @Published var toastMessage: String?

    let store: ClipboardStore
    let settings: AppSettings
    private var cancellables = Set<AnyCancellable>()
    private var toastDismissWorkItem: DispatchWorkItem?

    var onSelectItem: ((ClipboardItem) -> Void)?
    var onRequestClose: (() -> Void)?
    var onRequestClearAll: (() -> Void)?

    init(store: ClipboardStore, settings: AppSettings) {
        self.store = store
        self.settings = settings

        store.changesPublisher
            .debounce(for: .milliseconds(60), scheduler: DispatchQueue.main)
            .sink { [weak self] in
                self?.reload()
            }
            .store(in: &cancellables)

        reload()
    }

    func reload() {
        let fetched = (try? store.fetchItems(
            filter: selectedFilter,
            searchQuery: searchQuery,
            limit: AppConfig.maxHistoryCount
        )) ?? []
        let count = (try? store.totalCount()) ?? fetched.count

        items = fetched
        totalCount = count
        if items.isEmpty {
            selectedIndex = 0
        } else if selectedIndex >= items.count {
            selectedIndex = max(0, items.count - 1)
        }
    }

    func prepareForPresentation() {
        searchQuery = ""
        selectedFilter = .all
        selectedIndex = 0
        toastMessage = nil
        reload()
    }

    func moveSelection(delta: Int) {
        guard !items.isEmpty else { return }
        let next = min(max(0, selectedIndex + delta), items.count - 1)
        selectedIndex = next
    }

    func selectCurrentItem() {
        guard items.indices.contains(selectedIndex) else { return }
        copyItem(items[selectedIndex])
    }

    func copyItem(_ item: ClipboardItem) {
        showToast(settings.autoPasteEnabled && PasteService.isAccessibilityTrusted()
                  ? "已复制并粘贴"
                  : "已重新复制到剪贴板")
        onSelectItem?(item)
    }

    func deleteItem(_ item: ClipboardItem) {
        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
            try? store.delete(id: item.id)
            reload()
        }
    }

    func deleteSelectedItem() {
        guard items.indices.contains(selectedIndex) else { return }
        deleteItem(items[selectedIndex])
    }

    func showToast(_ message: String) {
        toastDismissWorkItem?.cancel()
        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
            toastMessage = message
        }
        let work = DispatchWorkItem { [weak self] in
            withAnimation(.easeOut(duration: 0.2)) {
                self?.toastMessage = nil
            }
        }
        toastDismissWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1, execute: work)
    }
}
