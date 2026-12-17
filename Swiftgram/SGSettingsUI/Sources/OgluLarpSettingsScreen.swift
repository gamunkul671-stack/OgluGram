import Foundation
import UIKit
import Display
import SwiftSignalKit
import AccountContext
import TelegramCore
import TelegramPresentationData
import PresentationDataUtils
import ItemListUI
import PromptUI
import UndoUI
import SGItemListUI
import SGSimpleSettings
import SGStrings
import AyuGramProfileExtras

private enum OgluLarpSection: Int32 {
    case oglu
    case profile
    case balances
    case nft
    case channel
    case sync
}

private enum OgluLarpToggle: Equatable {
    case saveDeleted
    case bypassNoForwards
    case allowScreenshots
    case showIds
    case larpVisualMenu
    case localPremium
    case fakeUsernamesShow
    case fakeHold
    case fakeMajor
    case spendBalanceOnMarket
    case larpFakeGifts
    case hideRegularGifts
    case fakeChannelEnabled
}

private enum OgluLarpAction: Equatable {
    case deletedHistory
    case fakeUsernames
    case fakePhone
    case copyProfile
    case resetProfile
    case fakeLevel
    case fakeStars
    case fakeTon
    case fakeNfts
    case wearNft
    case profileExtras
    case fakeChannelLink
    case fakeChannelSubs
    case addLocalAdminChannel
    case editLocalAdminChannel(Int64)
    case syncNow
    case backupCreate
    case backupRestore
    case resetAll
}

private enum OgluLarpEntry: ItemListNodeEntry {
    case header(id: Int, section: OgluLarpSection, text: String)
    case toggle(id: Int, section: OgluLarpSection, key: OgluLarpToggle, title: String, value: Bool)
    case link(id: Int, section: OgluLarpSection, action: OgluLarpAction, title: String, label: String, isDestructive: Bool)
    case footer(id: Int, section: OgluLarpSection, text: String)

    var section: ItemListSectionId {
        switch self {
        case let .header(_, section, _),
             let .toggle(_, section, _, _, _),
             let .link(_, section, _, _, _, _),
             let .footer(_, section, _):
            return section.rawValue
        }
    }

    var stableId: Int {
        switch self {
        case let .header(id, _, _),
             let .toggle(id, _, _, _, _),
             let .link(id, _, _, _, _, _),
             let .footer(id, _, _):
            return id
        }
    }

    static func <(lhs: OgluLarpEntry, rhs: OgluLarpEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! OgluLarpArguments
        switch self {
        case let .header(_, _, text):
            return ItemListSectionHeaderItem(presentationData: presentationData, text: text, sectionId: self.section)
        case let .toggle(_, _, key, title, value):
            return ItemListSwitchItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: title,
                value: value,
                sectionId: self.section,
                style: .blocks,
                updated: { newValue in
                    arguments.toggle(key, newValue)
                }
            )
        case let .link(_, _, action, title, label, isDestructive):
            if isDestructive {
                return ItemListActionItem(
                    presentationData: presentationData,
                    systemStyle: .glass,
                    title: title,
                    kind: .destructive,
                    alignment: .natural,
                    sectionId: self.section,
                    style: .blocks,
                    action: {
                        arguments.action(action)
                    }
                )
            }
            return ItemListDisclosureItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: title,
                label: label,
                sectionId: self.section,
                style: .blocks,
                action: {
                    arguments.action(action)
                }
            )
        case let .footer(_, _, text):
            return ItemListTextItem(presentationData: presentationData, text: .plain(text), sectionId: self.section)
        }
    }
}

private final class OgluLarpArguments {
    let toggle: (OgluLarpToggle, Bool) -> Void
    let action: (OgluLarpAction) -> Void

    init(toggle: @escaping (OgluLarpToggle, Bool) -> Void, action: @escaping (OgluLarpAction) -> Void) {
        self.toggle = toggle
        self.action = action
    }
}

private func ogluLarpEntries(data: PresentationData) -> [OgluLarpEntry] {
    let ayu = AyuGramSettings.shared
    let privacy = ayu.snapshot
    let extra = ayu.extra
    let client = ayu.client
    let larp = OgluLarpSettings.shared.snapshot
    let off = "Выкл"

    var entries: [OgluLarpEntry] = []

    // OgluGram section
    entries.append(.header(id: 100, section: .oglu, text: "OgluGram"))
    entries.append(.toggle(id: 110, section: .oglu, key: .saveDeleted, title: "Сохранять удалённые сообщения", value: privacy.messageHistory))
    entries.append(.link(id: 115, section: .oglu, action: .deletedHistory, title: "История удалённых сообщений", label: "", isDestructive: false))
    entries.append(.toggle(id: 120, section: .oglu, key: .bypassNoForwards, title: "Обход запрета пересыла и копирования", value: extra.ignoreCopyProtection))
    entries.append(.toggle(id: 130, section: .oglu, key: .allowScreenshots, title: "Разрешить скриншоты", value: extra.allowScreenshots))
    entries.append(.toggle(id: 140, section: .oglu, key: .showIds, title: "Показывать ID в профиле", value: SGSimpleSettings.shared.showProfileId))

    // Профиль section
    entries.append(.header(id: 200, section: .profile, text: "Профиль"))
    entries.append(.toggle(id: 210, section: .profile, key: .larpVisualMenu, title: "Визуальное меню Larp", value: larp.larpVisualMenu))
    entries.append(.toggle(id: 220, section: .profile, key: .localPremium, title: "Локальный Premium", value: client.localPremium))
    entries.append(.link(id: 230, section: .profile, action: .fakeUsernames, title: "Фейковые юзернеймы", label: larp.fakeFragmentUsernames.isEmpty ? off : larp.fakeFragmentUsernames, isDestructive: false))
    entries.append(.toggle(id: 240, section: .profile, key: .fakeUsernamesShow, title: "Показывать фейковые юзернеймы", value: larp.fakeUsernamesShow))
    entries.append(.link(id: 250, section: .profile, action: .fakePhone, title: "Фейковый номер телефона", label: larp.fakePhoneNumber.isEmpty ? off : larp.fakePhoneNumber, isDestructive: false))
    let clonedTitle = larp.clonedUserId != 0 ? "\(larp.clonedFirstName) \(larp.clonedLastName)".trimmingCharacters(in: .whitespaces) : off
    entries.append(.link(id: 260, section: .profile, action: .copyProfile, title: "Скопировать профиль (@username / ID)", label: clonedTitle.isEmpty ? "ID \(larp.clonedUserId)" : clonedTitle, isDestructive: false))
    if larp.clonedUserId != 0 {
        entries.append(.link(id: 265, section: .profile, action: .resetProfile, title: "Сбросить клон профиля", label: "", isDestructive: true))
    }
    entries.append(.link(id: 270, section: .profile, action: .fakeLevel, title: "Фейковый уровень профиля", label: larp.fakeProfileLevel > 0 ? "\(larp.fakeProfileLevel)" : off, isDestructive: false))
    entries.append(.toggle(id: 280, section: .profile, key: .fakeHold, title: "Hold (значок холда)", value: larp.fakeProfileHold))
    entries.append(.toggle(id: 290, section: .profile, key: .fakeMajor, title: "Major (значок Major)", value: larp.fakeProfileMajor))
    entries.append(.link(id: 295, section: .profile, action: .profileExtras, title: "Оформление профиля и облако (Profile Extras)", label: "", isDestructive: false))

    // Балансы section
    entries.append(.header(id: 300, section: .balances, text: "Балансы"))
    entries.append(.link(id: 310, section: .balances, action: .fakeStars, title: "Фейковый баланс Stars", label: AyuGramLarpBalance.stars.map { "\($0)" } ?? off, isDestructive: false))
    entries.append(.link(id: 320, section: .balances, action: .fakeTon, title: "Фейковый баланс TON", label: AyuGramLarpBalance.tonNano.map { AyuGramLarpBalance.formatTon($0) } ?? off, isDestructive: false))
    entries.append(.toggle(id: 330, section: .balances, key: .spendBalanceOnMarket, title: "Тратить звёзды/GRAM в маркете", value: larp.spendBalanceOnMarket))

    // NFT section
    entries.append(.header(id: 400, section: .nft, text: "NFT"))
    entries.append(.link(id: 410, section: .nft, action: .fakeNfts, title: "Фейковые NFT (slug)", label: larp.fakeNftSlug.isEmpty ? off : larp.fakeNftSlug, isDestructive: false))
    entries.append(.toggle(id: 420, section: .nft, key: .larpFakeGifts, title: "Фейковые подарки", value: larp.larpFakeGifts))
    entries.append(.link(id: 430, section: .nft, action: .wearNft, title: "Надетый NFT (Wear)", label: larp.wearGiftSlug.isEmpty ? off : larp.wearGiftSlug, isDestructive: false))
    entries.append(.toggle(id: 440, section: .nft, key: .hideRegularGifts, title: "Скрыть обычные подарки", value: larp.hideRegularGifts))

    // Канал section
    entries.append(.header(id: 500, section: .channel, text: "Канал"))
    entries.append(.toggle(id: 510, section: .channel, key: .fakeChannelEnabled, title: "Фейковый личный канал", value: larp.fakePersonalChannelEnabled))
    entries.append(.link(id: 520, section: .channel, action: .fakeChannelLink, title: "Ссылка на канал", label: larp.fakePersonalChannelLink.isEmpty ? off : larp.fakePersonalChannelLink, isDestructive: false))
    entries.append(.link(id: 530, section: .channel, action: .fakeChannelSubs, title: "Подписчики канала", label: larp.fakePersonalChannelSubscribers > 0 ? "\(larp.fakePersonalChannelSubscribers)" : off, isDestructive: false))
    entries.append(.link(id: 540, section: .channel, action: .addLocalAdminChannel, title: "Добавить локальный канал-админку", label: "+", isDestructive: false))
    for (index, overlay) in larp.localAdminChannels.enumerated() {
        let title = overlay.title.isEmpty ? (overlay.link.isEmpty ? "id:\(overlay.chatId)" : overlay.link) : overlay.title
        var label = overlay.enabled ? "Вкл" : off
        if overlay.participantsCount > 0 {
            label += " · \(overlay.participantsCount)"
        }
        entries.append(.link(id: 550 + index, section: .channel, action: .editLocalAdminChannel(overlay.chatId), title: title, label: label, isDestructive: false))
    }
    entries.append(.footer(id: 599, section: .channel, text: "Локальные каналы отображаются только у вас на устройстве."))

    // Синхронизация и бэкапы section
    entries.append(.header(id: 600, section: .sync, text: "Синхронизация и бэкапы"))
    entries.append(.link(id: 610, section: .sync, action: .syncNow, title: "Синхронизировать сейчас", label: "Облако OgluGram", isDestructive: false))
    entries.append(.link(id: 620, section: .sync, action: .backupCreate, title: "Создать копию (.profile)", label: "Documents/OgluGram", isDestructive: false))
    let backupsCount = OgluLarpSettings.shared.listBackups().count
    entries.append(.link(id: 630, section: .sync, action: .backupRestore, title: "Восстановить из копии", label: backupsCount > 0 ? "\(backupsCount) файл." : "Пусто", isDestructive: false))
    entries.append(.link(id: 640, section: .sync, action: .resetAll, title: "Удалить все данные OgluGram", label: "", isDestructive: true))

    return entries
}

public func ogluLarpSettingsScreen(context: AccountContext) -> ViewController {
    var pushImpl: ((ViewController) -> Void)?
    var presentImpl: ((ViewController) -> Void)?
    var showToastImpl: ((String) -> Void)?

    let settingsSignal = Signal<Void, NoError> { subscriber in
        subscriber.putNext(Void())
        let obs1 = NotificationCenter.default.addObserver(forName: AyuGramSettings.didChange, object: nil, queue: .main) { _ in
            subscriber.putNext(Void())
        }
        let obs2 = NotificationCenter.default.addObserver(forName: AyuGramLarpBalance.didChange, object: nil, queue: .main) { _ in
            subscriber.putNext(Void())
        }
        let obs3 = NotificationCenter.default.addObserver(forName: OgluLarpSettings.didChange, object: nil, queue: .main) { _ in
            subscriber.putNext(Void())
        }
        return ActionDisposable {
            NotificationCenter.default.removeObserver(obs1)
            NotificationCenter.default.removeObserver(obs2)
            NotificationCenter.default.removeObserver(obs3)
        }
    }

    let arguments = OgluLarpArguments(
        toggle: { key, value in
            switch key {
            case .saveDeleted:
                AyuGramSettings.shared.update { $0.messageHistory = value }
            case .bypassNoForwards:
                AyuGramSettings.shared.updateExtra { $0.ignoreCopyProtection = value }
            case .allowScreenshots:
                AyuGramSettings.shared.updateExtra { $0.allowScreenshots = value }
            case .showIds:
                SGSimpleSettings.shared.showProfileId = value
                NotificationCenter.default.post(name: AyuGramSettings.didChange, object: nil)
            case .larpVisualMenu:
                OgluLarpSettings.shared.update { $0.larpVisualMenu = value }
            case .localPremium:
                AyuGramSettings.shared.updateClient { $0.localPremium = value }
            case .fakeUsernamesShow:
                OgluLarpSettings.shared.update { $0.fakeUsernamesShow = value }
            case .fakeHold:
                OgluLarpSettings.shared.update { $0.fakeProfileHold = value }
            case .fakeMajor:
                OgluLarpSettings.shared.update { $0.fakeProfileMajor = value }
            case .spendBalanceOnMarket:
                OgluLarpSettings.shared.update { $0.spendBalanceOnMarket = value }
            case .larpFakeGifts:
                OgluLarpSettings.shared.update { $0.larpFakeGifts = value }
            case .hideRegularGifts:
                OgluLarpSettings.shared.update { $0.hideRegularGifts = value }
            case .fakeChannelEnabled:
                OgluLarpSettings.shared.update { $0.fakePersonalChannelEnabled = value }
            }
        },
        action: { action in
            let data = context.sharedContext.currentPresentationData.with { $0 }
            let larp = OgluLarpSettings.shared.snapshot
            switch action {
            case .deletedHistory:
                pushImpl?(ayuGramDeletedChatsController(context: context, keptMessages: true))
            case .profileExtras:
                pushImpl?(ayuGramProfileExtrasController(context: context))
            case .fakeStars:
                presentImpl?(promptController(context: context, text: "Введите фейковый баланс Stars (пусто — выкл):", value: AyuGramLarpBalance.stars.map { "\($0)" } ?? "", placeholder: "1000000", characterLimit: 15, apply: { value in
                    if let value {
                        AyuGramLarpBalance.stars = AyuGramLarpBalance.parseStars(value)
                    }
                }))
            case .fakeTon:
                presentImpl?(promptController(context: context, text: "Введите фейковый баланс TON (пусто — выкл):", value: AyuGramLarpBalance.tonNano.map { AyuGramLarpBalance.formatTon($0) } ?? "", placeholder: "12.5", characterLimit: 20, apply: { value in
                    if let value {
                        AyuGramLarpBalance.tonNano = AyuGramLarpBalance.parseTon(value)
                    }
                }))
            case .fakeUsernames:
                presentImpl?(promptController(context: context, text: "Фейковые юзернеймы (через запятую):", value: larp.fakeFragmentUsernames, placeholder: "username1, username2", characterLimit: 300, apply: { value in
                    if let value {
                        OgluLarpSettings.shared.update { $0.fakeFragmentUsernames = value.trimmingCharacters(in: .whitespacesAndNewlines) }
                    }
                }))
            case .fakePhone:
                presentImpl?(promptController(context: context, text: "Фейковый номер телефона:", value: larp.fakePhoneNumber, placeholder: "+888 8 824", characterLimit: 32, apply: { value in
                    if let value {
                        OgluLarpSettings.shared.update { $0.fakePhoneNumber = value.trimmingCharacters(in: .whitespacesAndNewlines) }
                    }
                }))
            case .copyProfile:
                presentImpl?(promptController(context: context, text: "Введите @username или ID профиля для копирования:", value: "", placeholder: "@username или 123456789", characterLimit: 64, apply: { value in
                    guard let raw = value?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
                        return
                    }
                    let clean = raw.hasPrefix("@") ? String(raw.dropFirst()) : raw
                    if let uid = Int64(clean) {
                        OgluLarpSettings.shared.update {
                            $0.clonedUserId = uid
                            $0.clonedFirstName = "User \(uid)"
                            $0.clonedLastName = ""
                        }
                        showToastImpl?("Профиль \(uid) скопирован")
                    } else {
                        let _ = (context.engine.peers.resolvePeerByName(name: clean, referrer: nil)
                        |> deliverOnMainQueue).start(next: { result in
                            if case let .result(peer) = result, let peer {
                                OgluLarpSettings.shared.update {
                                    $0.clonedUserId = peer.id.id._internalGetInt64Value()
                                    $0.clonedFirstName = peer.debugDisplayTitle
                                    $0.clonedLastName = ""
                                }
                                showToastImpl?("Профиль \(peer.debugDisplayTitle) скопирован")
                            } else {
                                showToastImpl?("Пользователь не найден")
                            }
                        })
                    }
                }))
            case .resetProfile:
                OgluLarpSettings.shared.update {
                    $0.clonedUserId = 0
                    $0.clonedFirstName = ""
                    $0.clonedLastName = ""
                    $0.clonedBio = ""
                }
                showToastImpl?("Клон профиля сброшен")
            case .fakeLevel:
                presentImpl?(promptController(context: context, text: "Фейковый уровень профиля (0 — выкл):", value: larp.fakeProfileLevel > 0 ? "\(larp.fakeProfileLevel)" : "", placeholder: "10", characterLimit: 6, apply: { value in
                    if let value {
                        let parsed = Int(value.filter { $0.isNumber }) ?? 0
                        OgluLarpSettings.shared.update { $0.fakeProfileLevel = max(0, parsed) }
                    }
                }))
            case .fakeNfts:
                presentImpl?(promptController(context: context, text: "Ссылки или slug NFT (через запятую):", value: larp.fakeNftSlug, placeholder: "https://t.me/nft/PlushPepe-1", characterLimit: 500, apply: { value in
                    if let value {
                        OgluLarpSettings.shared.update { $0.fakeNftSlug = OgluLarpSettings.extractNftSlugs(from: value) }
                    }
                }))
            case .wearNft:
                presentImpl?(promptController(context: context, text: "Надетый NFT (ссылка t.me/nft/... или slug):", value: larp.wearGiftSlug, placeholder: "PlushPepe-1", characterLimit: 200, apply: { value in
                    if let value {
                        OgluLarpSettings.shared.update { $0.wearGiftSlug = OgluLarpSettings.extractNftSlugs(from: value) }
                    }
                }))
            case .fakeChannelLink:
                presentImpl?(promptController(context: context, text: "Ссылка на фейковый личный канал:", value: larp.fakePersonalChannelLink, placeholder: "https://t.me/channel", characterLimit: 200, apply: { value in
                    if let value {
                        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                        OgluLarpSettings.shared.update {
                            $0.fakePersonalChannelLink = trimmed
                            $0.fakePersonalChannelEnabled = !trimmed.isEmpty
                        }
                    }
                }))
            case .fakeChannelSubs:
                presentImpl?(promptController(context: context, text: "Подписчики канала (0 — выкл):", value: larp.fakePersonalChannelSubscribers > 0 ? "\(larp.fakePersonalChannelSubscribers)" : "", placeholder: "10000", characterLimit: 12, apply: { value in
                    if let value {
                        let parsed = Int(value.filter { $0.isNumber }) ?? 0
                        OgluLarpSettings.shared.update { $0.fakePersonalChannelSubscribers = max(0, parsed) }
                    }
                }))
            case .addLocalAdminChannel:
                presentImpl?(promptController(context: context, text: "Ссылка или @username канала:", value: "", placeholder: "https://t.me/channel", characterLimit: 200, apply: { value in
                    guard let link = value?.trimmingCharacters(in: .whitespacesAndNewlines), !link.isEmpty else {
                        return
                    }
                    let clean = link.replacingOccurrences(of: "https://t.me/", with: "").replacingOccurrences(of: "@", with: "")
                    let id = Int64(abs(clean.hashValue))
                    OgluLarpSettings.shared.update { state in
                        state.localAdminChannels.removeAll { $0.chatId == id }
                        state.localAdminChannels.append(OgluLarpChannelOverlay(chatId: id, link: link, title: clean, username: clean, participantsCount: 10000, fakeAdmins: "", enabled: true))
                    }
                    showToastImpl?("Канал добавлен")
                }))
            case let .editLocalAdminChannel(chatId):
                guard let overlay = larp.localAdminChannels.first(where: { $0.chatId == chatId }) else {
                    return
                }
                let sheet = ActionSheetController(presentationData: data)
                sheet.setItemGroups([
                    ActionSheetItemGroup(items: [
                        ActionSheetButtonItem(title: overlay.enabled ? "Отключить" : "Включить", color: .accent, action: { [weak sheet] in
                            sheet?.dismissAnimated()
                            OgluLarpSettings.shared.update { state in
                                if let idx = state.localAdminChannels.firstIndex(where: { $0.chatId == chatId }) {
                                    state.localAdminChannels[idx].enabled.toggle()
                                }
                            }
                        }),
                        ActionSheetButtonItem(title: "Удалить канал", color: .destructive, action: { [weak sheet] in
                            sheet?.dismissAnimated()
                            OgluLarpSettings.shared.update { state in
                                state.localAdminChannels.removeAll { $0.chatId == chatId }
                            }
                        })
                    ]),
                    ActionSheetItemGroup(items: [
                        ActionSheetButtonItem(title: data.strings.Common_Cancel, color: .accent, font: .bold, action: { [weak sheet] in
                            sheet?.dismissAnimated()
                        })
                    ])
                ])
                presentImpl?(sheet)
            case .syncNow:
                AyuGramProfileRelay.shared.refreshVisible()
                showToastImpl?("Синхронизация отправлена")
            case .backupCreate:
                if let url = OgluLarpSettings.shared.createBackup() {
                    showToastImpl?("Сохранено: \(url.lastPathComponent)")
                } else {
                    showToastImpl?("Ошибка создания копии")
                }
            case .backupRestore:
                let backups = OgluLarpSettings.shared.listBackups()
                guard !backups.isEmpty else {
                    showToastImpl?("Копии не найдены в Documents/OgluGram")
                    return
                }
                let sheet = ActionSheetController(presentationData: data)
                let items: [ActionSheetItem] = backups.prefix(10).map { url in
                    ActionSheetButtonItem(title: url.lastPathComponent, color: .accent, action: { [weak sheet] in
                        sheet?.dismissAnimated()
                        let ok = OgluLarpSettings.shared.restoreBackup(from: url)
                        showToastImpl?(ok ? "Восстановлено: \(url.lastPathComponent)" : "Ошибка восстановления")
                    })
                }
                let cancelGroup = ActionSheetItemGroup(items: [
                    ActionSheetButtonItem(title: data.strings.Common_Cancel, color: .accent, font: .bold, action: { [weak sheet] in
                        sheet?.dismissAnimated()
                    })
                ])
                sheet.setItemGroups([ActionSheetItemGroup(items: items), cancelGroup])
                presentImpl?(sheet)
            case .resetAll:
                presentImpl?(textAlertController(context: context, title: "Удалить все данные OgluGram?", text: "Сбросятся баланс, подарки, username, номер, уровень, канал, wear и клон профиля.", actions: [
                    TextAlertAction(type: .destructiveAction, title: "Удалить", action: {
                        OgluLarpSettings.shared.resetAll()
                        showToastImpl?("Все данные сброшены")
                    }),
                    TextAlertAction(type: .defaultAction, title: data.strings.Common_Cancel, action: {})
                ]))
            }
        }
    )

    let signal = combineLatest(context.sharedContext.presentationData, settingsSignal)
    |> deliverOnMainQueue
    |> map { presentationData, _ -> (ItemListControllerState, (ItemListNodeState, Any)) in
        let controllerState = ItemListControllerState(
            presentationData: ItemListPresentationData(presentationData),
            title: .text("OgluGram"),
            leftNavigationButton: nil,
            rightNavigationButton: nil,
            backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back),
            animateChanges: false
        )
        let listState = ItemListNodeState(
            presentationData: ItemListPresentationData(presentationData),
            entries: ogluLarpEntries(data: presentationData),
            style: .blocks,
            animateChanges: true
        )
        return (controllerState, (listState, arguments))
    }

    let controller = ItemListController(context: context, state: signal)
    pushImpl = { [weak controller] c in
        (controller?.navigationController as? NavigationController)?.pushViewController(c)
    }
    presentImpl = { [weak controller] c in
        controller?.present(c, in: .window(.root))
    }
    showToastImpl = { [weak controller] text in
        guard let controller else { return }
        let presentationData = context.sharedContext.currentPresentationData.with { $0 }
        controller.present(UndoOverlayController(presentationData: presentationData, content: .info(title: nil, text: text, timeout: nil, customUndoText: nil), elevatedLayout: false, action: { _ in return false }), in: .current)
    }
    return controller
}
